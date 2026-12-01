require "test_helper"
require "rake"
require_relative "../support/giveaway_test_helper"

class CodexTimelineImporterTest < ActiveSupport::TestCase
  self.fixture_table_names = []
  include GiveawayTestData

  setup { @dir = Pathname.new(Dir.mktmpdir("codex-timeline")) }
  teardown { FileUtils.remove_entry(@dir) }

  def write(path, data)
    file = @dir.join(path)
    FileUtils.mkdir_p(file.dirname)
    file.write(data.to_yaml)
  end

  def import(prune: false)
    Codex::TimelineImporter.new(root: @dir, prune: prune).call
  end

  def write_sample
    write("eras.yml", [
      { "slug" => "messer-era", "name" => "Messer Era", "start_year" => 2546, "end_year" => 2792, "color" => "#a88f8f" },
      { "slug" => "modern-empire", "name" => "Modern Empire", "start_year" => 2792 }
    ])
    write("entries/2500s.yml", [
      { "slug" => "2546-messer", "title" => "Ivar Messer becomes Imperator", "caption" => "Messer takes power",
        "year" => 2546, "era" => "messer-era", "article" => "Ivar Messer", "importance" => 3 }
    ])
    write("entries/2900s.yml", [
      { "slug" => "2956-present", "title" => "Present day", "year" => 2956, "era" => "modern-empire",
        "published" => false }
    ])
  end

  test "import is an idempotent upsert by slug that links eras and articles" do
    article = Article.create!(title: "Ivar Messer", article_type: "lore", user: make_user("codex"))
    write_sample

    first = import
    assert_equal [2, 0, 0], [first.eras_created, first.eras_updated, first.eras_unchanged]
    assert_equal [2, 0, 0], [first.entries_created, first.entries_updated, first.entries_unchanged]

    messer = TimelineEntry.find_by!(slug: "2546-messer")
    assert_equal "messer-era", messer.timeline_era.slug
    assert_equal article, messer.article
    assert_equal 3, messer.importance
    assert_equal false, TimelineEntry.find_by!(slug: "2956-present").published
    assert TimelineEra.find_by!(slug: "modern-empire").ongoing?

    second = import
    assert_equal [0, 0, 2], [second.eras_created, second.eras_updated, second.eras_unchanged]
    assert_equal [0, 0, 2], [second.entries_created, second.entries_updated, second.entries_unchanged]
    assert_equal 2, TimelineEra.count
    assert_equal 2, TimelineEntry.count
  end

  test "changed YAML updates the existing row" do
    write_sample
    import
    write("entries/2500s.yml", [{ "slug" => "2546-messer", "title" => "Messer crowned", "year" => 2546 }])

    result = import
    assert_equal 1, result.entries_updated
    entry = TimelineEntry.find_by!(slug: "2546-messer")
    assert_equal "Messer crowned", entry.title
    assert_nil entry.timeline_era
  end

  test "a missing article is a warning, not a failure" do
    write_sample
    result = import
    assert_nil TimelineEntry.find_by!(slug: "2546-messer").article
    assert_match "no Codex article titled 'Ivar Messer'", result.warnings.join
  end

  test "an unknown era rolls the whole import back" do
    write_sample
    write("entries/2600s.yml", [{ "slug" => "bad", "title" => "Bad", "year" => 2600, "era" => "nope" }])

    error = assert_raises(Codex::TimelineImporter::Error) { import }
    assert_match "unknown era 'nope'", error.message
    assert_equal 0, TimelineEra.count
    assert_equal 0, TimelineEntry.count
  end

  test "unknown keys and duplicate slugs are rejected" do
    write("entries/2500s.yml", [{ "slug" => "x", "title" => "X", "year" => 2500, "colour" => "red" }])
    assert_raises(Codex::TimelineImporter::Error) { import }

    write("entries/2500s.yml", [{ "slug" => "x", "title" => "X", "year" => 2500 },
                                { "slug" => "x", "title" => "Y", "year" => 2501 }])
    assert_raises(Codex::TimelineImporter::Error) { import }
  end

  test "prune deletes entries no longer in the YAML only when asked" do
    write_sample
    import
    write("entries/2900s.yml", [])

    assert_equal 0, import.entries_pruned
    assert TimelineEntry.exists?(slug: "2956-present")

    assert_equal 1, import(prune: true).entries_pruned
    assert_not TimelineEntry.exists?(slug: "2956-present")
    assert TimelineEntry.exists?(slug: "2546-messer")
  end

  test "the shipped starter content imports cleanly" do
    result = Codex::TimelineImporter.new.call
    assert_operator result.eras_created, :>=, 6
    assert_operator result.entries_created, :>=, 15
    assert TimelineEntry.where(timeline_era_id: nil).none?, "every starter entry has an era"
    assert_equal 2956, TimelineEntry.visible.last.year
  end

  test "the rake task prints the summary" do
    Rails.application.load_tasks unless Rake::Task.task_defined?("codex:timeline:import")
    task = Rake::Task["codex:timeline:import"]
    task.reenable
    output = capture_io { task.invoke }.first
    assert_match(/Eras:\s+\d+ created/, output)
    assert_match(/Entries:\s+\d+ created/, output)
  end
end
