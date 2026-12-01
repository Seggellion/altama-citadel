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

  test "the timeline renders for a legacy appended state and shows every dated event" do
    Event.create!(title: "Old conquest", start_date: Time.zone.local(2022, 4, 29), event_type: 1)
    Event.create!(title: "Practice Run", start_date: Time.zone.local(2026, 1, 10))
    Event.create!(title: "Undated", start_date: nil)
    task = codex_task("article|12,timeline")

    html = ApplicationController.render(partial: "desktop/apps/codex",
                                        locals: { task: task },
                                        assigns: { current_user: @user })
    doc = Nokogiri::HTML.fragment(html)

    assert doc.at_css("table.timeline-grid"), "timeline table rendered"
    years = doc.css(".timeline-header").map { |h| h.text.strip }
    assert_equal (2022..2026).map(&:to_s), years
    titles = doc.css(".event > span").map { |s| s.text.strip }
    assert_equal ["Old conquest", "Practice Run"], titles
  end
end
