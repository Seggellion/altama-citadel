require "yaml"

module Codex
  # Loads Codex timeline content from YAML and upserts it by slug, idempotently.
  #
  #   db/timeline/eras.yml           - list of eras
  #   db/timeline/entries/*.yml      - lists of entries (one file per century, e.g. 2500s.yml)
  #
  # Entries refer to an era by its slug (`era:`) and to a Codex article by its title (`article:`).
  # Entries and eras may name an icon (`icon: file.png`) in app/assets/images/codex/timeline/
  # (ICON_DIR), stored as the asset path "codex/timeline/file.png".
  # Everything runs in one transaction: any invalid row, unknown era or missing icon file rolls the
  # whole import back. With prune: true, entries whose slug no longer appears in the YAML are
  # deleted (eras are kept).
  class TimelineImporter
    class Error < StandardError; end

    ERA_KEYS = %w[slug name caption start_year end_year lane color position icon].freeze
    ENTRY_KEYS = %w[slug title caption year month day era article importance published icon].freeze
    ICON_ASSET_PREFIX = "codex/timeline".freeze
    ICON_EXTENSIONS = %w[.png .gif .jpg .jpeg .svg .webp].freeze

    def self.icon_dir
      Rails.root.join("app/assets/images", ICON_ASSET_PREFIX)
    end

    Result = Struct.new(:eras_created, :eras_updated, :eras_unchanged,
                        :entries_created, :entries_updated, :entries_unchanged,
                        :entries_pruned, :warnings, keyword_init: true) do
      def summary
        lines = [
          "Eras:    #{eras_created} created, #{eras_updated} updated, #{eras_unchanged} unchanged",
          "Entries: #{entries_created} created, #{entries_updated} updated, #{entries_unchanged} unchanged, " \
          "#{entries_pruned} pruned"
        ]
        lines + warnings.map { |w| "Warning: #{w}" }
      end
    end

    def self.default_root
      Rails.root.join("db/timeline")
    end

    def initialize(root: self.class.default_root, prune: false, icon_dir: self.class.icon_dir)
      @root = Pathname.new(root)
      @prune = prune
      @icon_dir = Pathname.new(icon_dir)
    end

    def call
      @result = Result.new(eras_created: 0, eras_updated: 0, eras_unchanged: 0,
                           entries_created: 0, entries_updated: 0, entries_unchanged: 0,
                           entries_pruned: 0, warnings: [])
      ActiveRecord::Base.transaction do
        import_eras
        seen = import_entries
        prune_entries(seen) if @prune
      end
      @result
    end

    private

    def import_eras
      rows = load_rows(@root.join("eras.yml"), ERA_KEYS)
      check_duplicate_slugs(rows, "era")
      rows.each do |row, source|
        era = TimelineEra.find_or_initialize_by(slug: row.fetch("slug"))
        era.assign_attributes(
          name: row["name"],
          caption: row["caption"],
          start_year: row["start_year"],
          end_year: row["end_year"],
          lane: row["lane"] || 0,
          color: row["color"],
          position: row["position"] || 0,
          icon_path: icon_path(row["icon"], source)
        )
        tally(era, source, :eras)
      end
    end

    def import_entries
      rows = Dir[@root.join("entries", "*.yml").to_s].sort.flat_map do |path|
        load_rows(Pathname.new(path), ENTRY_KEYS)
      end
      check_duplicate_slugs(rows, "entry")

      rows.map do |row, source|
        entry = TimelineEntry.find_or_initialize_by(slug: row.fetch("slug"))
        entry.assign_attributes(
          title: row["title"],
          caption: row["caption"],
          year: row["year"],
          month: row["month"],
          day: row["day"],
          timeline_era: find_era(row["era"], source),
          article: find_article(row["article"], source),
          importance: row["importance"] || 0,
          published: row.key?("published") ? row["published"] : true,
          icon_path: icon_path(row["icon"], source)
        )
        tally(entry, source, :entries)
        entry.slug
      end
    end

    def prune_entries(seen_slugs)
      stale = TimelineEntry.where.not(slug: seen_slugs)
      @result.entries_pruned = stale.count
      stale.find_each(&:destroy!)
    end

    # Returns [[row_hash, "file:index"], ...] after checking shape and keys.
    def load_rows(path, allowed_keys)
      return [] unless path.exist?

      data = YAML.safe_load(path.read, permitted_classes: [], aliases: false) || []
      raise Error, "#{path}: expected a list of items" unless data.is_a?(Array)

      data.each_with_index.map do |row, i|
        source = "#{path.relative_path_from(@root)} item #{i + 1}"
        raise Error, "#{source}: expected a mapping" unless row.is_a?(Hash)

        row = row.transform_keys(&:to_s)
        unknown = row.keys - allowed_keys
        raise Error, "#{source}: unknown key(s) #{unknown.join(', ')}" if unknown.any?
        raise Error, "#{source}: slug is required" if row["slug"].blank?

        [row, source]
      end
    end

    def check_duplicate_slugs(rows, kind)
      dupes = rows.map { |row, _| row["slug"] }.tally.select { |_, n| n > 1 }.keys
      raise Error, "duplicate #{kind} slug(s): #{dupes.join(', ')}" if dupes.any?
    end

    def find_era(slug, source)
      return nil if slug.blank?

      TimelineEra.find_by(slug: slug) || raise(Error, "#{source}: unknown era '#{slug}'")
    end

    # "codex/timeline/<name>" for an icon file that exists in the icon folder; nil when none given.
    def icon_path(name, source)
      return nil if name.blank?

      name = name.to_s.strip
      if name.start_with?("/") || name.split(%r{[/\\]}).include?("..")
        raise Error, "#{source}: icon '#{name}' must be a file name inside #{display_icon_dir}"
      end
      unless ICON_EXTENSIONS.include?(File.extname(name).downcase)
        raise Error, "#{source}: icon '#{name}' must be one of #{ICON_EXTENSIONS.join(', ')}"
      end
      raise Error, "#{source}: icon file '#{name}' not found in #{display_icon_dir}" unless @icon_dir.join(name).file?

      "#{ICON_ASSET_PREFIX}/#{name}"
    end

    def display_icon_dir
      @icon_dir.to_s.delete_prefix("#{Rails.root}/")
    end

    def find_article(title, source)
      return nil if title.blank?

      article = Article.find_by(title: title)
      @result.warnings << "#{source}: no Codex article titled '#{title}', left unlinked" unless article
      article
    end

    def tally(record, source, kind)
      if record.new_record?
        save!(record, source)
        @result["#{kind}_created"] += 1
      elsif record.changed?
        save!(record, source)
        @result["#{kind}_updated"] += 1
      else
        @result["#{kind}_unchanged"] += 1
      end
    end

    def save!(record, source)
      return if record.save

      raise Error, "#{source}: #{record.errors.full_messages.to_sentence}"
    end
  end
end
