require "test_helper"

class CodexTimelineHelperTest < ActionView::TestCase
  self.fixture_table_names = []
  include CodexTimelineHelper

  # Real assets in app/assets/images used as stand-ins for timeline art.
  ENTRY_ART = "codex_icon.png".freeze
  ERA_ART = "sundial.png".freeze

  def entry(icon_path: nil, era_icon: nil)
    era = TimelineEra.new(name: "Era", start_year: 2500, icon_path: era_icon)
    TimelineEntry.new(title: "Entry", year: 2546, icon_path: icon_path, timeline_era: era)
  end

  test "no year prefix" do
    assert_equal "", CodexTimelineHelper::YEAR_PREFIX
    assert_equal "2956", codex_year_label(2956)
    assert_equal "2956", codex_year_watermark(2956)
  end

  test "the entry's own icon wins over its era's" do
    icon = codex_timeline_icon(entry(icon_path: ENTRY_ART, era_icon: ERA_ART))
    assert icon.own
    assert_match(/codex_icon.*\.png/, icon.src)
  end

  test "falls back to the era icon" do
    icon = codex_timeline_icon(entry(era_icon: ERA_ART))
    assert icon.own
    assert_match(/sundial.*\.png/, icon.src)
  end

  test "falls back to the placeholder, with a 2x version" do
    icon = codex_timeline_icon(entry)
    assert_not icon.own
    assert_match %r{codex/timeline/placeholder.*\.png}, icon.src
    assert_match %r{codex/timeline/placeholder@2x.*\.png 2x}, icon.srcset
  end

  test "an icon file that has gone missing falls through to the next option" do
    icon = codex_timeline_icon(entry(icon_path: "codex/timeline/gone.png", era_icon: ERA_ART))
    assert_match(/sundial/, icon.src)
    assert_not codex_timeline_icon(entry(icon_path: "codex/timeline/gone.png")).own
  end
end
