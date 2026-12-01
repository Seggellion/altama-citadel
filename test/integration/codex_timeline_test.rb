require "test_helper"
require_relative "../support/giveaway_test_helper"

# Reaching the Codex timeline: codex#timeline sets the active screen, and the Codex window
# renders the timeline whenever it is the active (last) state segment.
class CodexTimelineTest < GiveawayIntegrationTestCase
  setup do
    @user = make_user("codex")
    @task_manager = TaskManager.create!(user: @user)
    login_as(@user)
  end

  def codex_task(state)
    Task.create!(task_manager_id: @task_manager.id, name: "Codex", state: state)
  end

  test "opening the timeline from an article replaces the state instead of appending" do
    task = codex_task("article|12")
    get codex_timeline_path
    assert_redirected_to root_path
    assert_equal "timeline", task.reload.state
  end

  test "opening the timeline without a Codex task redirects instead of crashing" do
    get codex_timeline_path
    assert_redirected_to root_path
  end

  test "opening an article from the timeline makes the article the active screen" do
    task = codex_task("timeline")
    get codex_article_path
    assert_redirected_to root_path
    assert_equal "article|", task.reload.state
  end

  def render_codex(task)
    html = ApplicationController.render(partial: "desktop/apps/codex",
                                        locals: { task: task },
                                        assigns: { current_user: @user })
    Nokogiri::HTML.fragment(html)
  end

  def seed_timeline
    messer = TimelineEra.create!(slug: "messer", name: "Messer Era", start_year: 2546, end_year: 2792, color: "#a88f8f")
    modern = TimelineEra.create!(slug: "modern", name: "Modern Empire", start_year: 2792)
    tevarin = TimelineEra.create!(slug: "tevarin", name: "Tevarin Wars", start_year: 2541, end_year: 2610, lane: 1)
    TimelineEntry.create!(title: "Ivar Messer becomes Imperator", caption: "Messer takes power", year: 2546,
                          timeline_era: messer, importance: 3)
    TimelineEntry.create!(title: "Messers overthrown", year: 2792, month: 3, timeline_era: modern)
    TimelineEntry.create!(title: "Minor point event", year: 2800, importance: 0)
    TimelineEntry.create!(title: "Draft", year: 2900, published: false)
    [messer, modern, tevarin]
  end

  # Production was deployed before db:migrate: the timeline must not raise (the production error
  # handler turns any exception into a blank page for the whole desktop).
  test "before the timeline migrations have run, the Codex shows a notice instead of raising" do
    task = codex_task("timeline")
    conn = ActiveRecord::Base.connection
    conn.execute("ALTER TABLE timeline_entries RENAME TO zz_hidden_timeline_entries") # rolled back with the test
    assert_not Codex::Timeline.available?

    doc = render_codex(task)
    assert doc.at_css(".enc-timeline--unavailable"), "notice rendered"
    assert_match "bin/rails db:migrate", doc.text
    assert_nil doc.at_css("[data-controller='codex-timeline']")
  end

  test "the era icon column is required too" do
    ActiveRecord::Base.connection.execute("ALTER TABLE timeline_eras DROP COLUMN icon_path") # rolled back with the test
    assert_not Codex::Timeline.available?
  end

  test "available once the tables exist" do
    assert Codex::Timeline.available?
  end

  test "the timeline renders for a legacy appended state" do
    seed_timeline
    doc = render_codex(codex_task("article|12,timeline"))
    assert doc.at_css(".enc-timeline[data-controller='codex-timeline']"), "Encarta timeline rendered"
    assert_nil doc.at_css(".codex-article-view, table.timeline-grid")
  end

  test "renders every visible entry, every overlapping era and the org events overlay" do
    eras = seed_timeline
    Event.create!(title: "Old conquest", start_date: Time.zone.local(2022, 4, 29, 20), event_type: 1)
    Event.create!(title: "Practice Run", start_date: Time.zone.local(2026, 1, 10, 20))
    Event.create!(title: "Undated", start_date: nil)

    doc = render_codex(codex_task("timeline"))

    entries = doc.css(".enc-entry")
    assert_equal TimelineEntry.visible.count, entries.size
    assert_equal TimelineEntry.visible.map(&:title), entries.map { |e| e["data-title"] }
    assert_not_includes entries.map { |e| e["data-title"] }, "Draft"
    assert_equal ["Mar 2792"], entries.select { |e| e["data-title"] == "Messers overthrown" }.map { |e| e["data-date"] }
    assert entries.find { |e| e["data-title"] == "Minor point event" }.at_css(".enc-entry__tick"), "icon-less minor event is a tick"
    placeholder = entries.find { |e| e["data-title"] == "Ivar Messer becomes Imperator" }.at_css(".enc-entry__icon--placeholder img")
    assert placeholder, "entry without icon art shows the placeholder"
    assert_match %r{codex/timeline/placeholder.*\.png}, placeholder["src"]
    assert_match %r{codex/timeline/placeholder@2x.*\.png 2x}, placeholder["srcset"]

    assert_equal eras.map(&:name).sort, doc.css(".enc-era").map { |e| e["data-name"] }.sort
    assert_equal 2, doc.css(".enc-band").size, "one stripe per lane"

    toggle = doc.at_css("input[type=checkbox][data-codex-timeline-target='orgToggle']")
    assert toggle, "org events toggle"
    assert_nil toggle["checked"], "org events are off by default"
    assert_equal ["Old conquest", "Practice Run"], doc.css(".enc-org-event").map { |e| e.at_css(".enc-org-event__label").text.split.first(2).join(" ") }
    assert_equal 2, doc.css(".enc-org-popups .event-details").size, "join/edit popups stay reachable"

    canvas = doc.at_css(".enc-canvas")
    # Starts at the earliest era (2541) rounded down to 25; ends 10 years after the present / last item.
    expected_span = [Codex::Calendar.current_sc_year, 2956].max + 10 - 2525
    assert_match "--span: #{expected_span};", canvas["style"]
    assert doc.at_css(".enc-find[hidden] input[data-codex-timeline-target='findInput']"), "Find an Event dialog"
    assert doc.at_css("button[data-action='codex-timeline#openFind']"), "Find an Event button"
  end
end
