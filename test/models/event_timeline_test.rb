require "test_helper"

# Event helpers used by the Codex timeline's org events band.
class EventTimelineTest < ActiveSupport::TestCase
  # Global fixtures cannot load (users.yml rows lack the NOT NULL username), so build records here.
  self.fixture_table_names = []

  test "timeline_dated includes every event type and skips undated events" do
    Event.create!(title: "Undated", start_date: nil)
    conquest = Event.create!(title: "Conquest", start_date: Time.zone.local(2023, 1, 21), event_type: 1)
    rally = Event.create!(title: "Rally", start_date: Time.zone.local(2026, 1, 10))

    assert_equal [conquest.id, rally.id].sort, Event.timeline_dated.pluck(:id).sort
  end

  test "an undated event is never considered started" do
    assert_equal false, Event.new(start_date: nil).started?
    assert Event.new(start_date: 1.day.ago).started?
    assert_not Event.new(start_date: 1.day.from_now).started?
  end

  test "series_title tolerates a missing series" do
    assert_nil Event.new(event_series_id: -1).series_title
  end
end
