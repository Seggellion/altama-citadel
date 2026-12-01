# View helpers for the Encarta-style Codex timeline (app/views/codex/timeline/*).
module CodexTimelineHelper
  # Shown before year numbers. The owner chose no prefix (2026-12-01): years read "2956".
  YEAR_PREFIX = "".freeze

  # Shown for entries with no icon of their own and none on their era. Original art, see
  # app/assets/images/codex/timeline/placeholder.svg.
  PLACEHOLDER_ICON = "codex/timeline/placeholder.png".freeze
  PLACEHOLDER_ICON_2X = "codex/timeline/placeholder@2x.png".freeze

  Icon = Struct.new(:src, :srcset, :own, keyword_init: true)

  # Year label as plain text: "2956" (or "<prefix> 2956" if YEAR_PREFIX is ever set).
  def codex_year_label(year)
    [YEAR_PREFIX.presence, year].compact.join(" ")
  end

  # Year label for the large watermark numbers (prefix, if any, in a <small>).
  def codex_year_watermark(year)
    return year.to_s if YEAR_PREFIX.blank?

    safe_join([content_tag(:small, YEAR_PREFIX), year.to_s], " ")
  end

  # The icon to show for an entry, in order: an attached file, the entry's icon (from the YAML
  # `icon:` key), its era's icon, else the placeholder. `own` is false only for the placeholder.
  def codex_timeline_icon(entry)
    return Icon.new(src: rails_blob_path(entry.icon, only_path: true), own: true) if entry.icon.attached?

    [entry.icon_path, entry.timeline_era&.icon_path].each do |path|
      src = codex_timeline_asset_path(path)
      return Icon.new(src: src, own: true) if src
    end
    Icon.new(src: asset_path(PLACEHOLDER_ICON), srcset: "#{asset_path(PLACEHOLDER_ICON_2X)} 2x", own: false)
  end

  private

  # Asset path for a stored icon path, or nil if it is blank or the file is not in the asset
  # pipeline (asset_path alone may fall back to a broken "/<path>" URL instead of failing).
  def codex_timeline_asset_path(path)
    return nil if path.blank? || !codex_timeline_asset_exists?(path)

    asset_path(path)
  rescue StandardError
    nil
  end

  def codex_timeline_asset_exists?(path)
    if (environment = Rails.application.assets)
      environment.find_asset(path).present?  # development/test: live Sprockets environment
    else
      Rails.application.assets_manifest.assets.key?(path)  # production: precompiled manifest
    end
  rescue StandardError
    false
  end
end
