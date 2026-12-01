require "test_helper"

# Event's Codex timeline helpers (one column per year, earliest to latest dated event).
class EventTimelineTest < ActiveSupport::TestCase
  # Global fixtures cannot load (users.yml rows lack the NOT NULL username), so build records here.
  self.fixture_table_names = []

  def make_event(title, start_date, event_type: nil)
    Event.create!(title: title, start_date: start_date, event_type: event_type)
  end

  test "with no events the timeline is a single column for the current year" do
    assert_equal Time.current.year, Event.timeline_first_year
    assert_equal 1, Event.totalYears
    assert_empty Event.timeline_events(0)
  end

  test "events without a start_date are ignored instead of crashing" do
    make_event("Undated", nil)
    dated = make_event("Dated", Time.zone.local(2024, 6, 1))

    assert_equal 2024, Event.timeline_first_year
    assert_equal 2024, Event.timeline_last_year
    assert_equal 1, Event.totalYears
    assert_equal [dated.id], Event.timeline_events(0).pluck(:id)
  end

  test "columns span from the earliest event and include every event type" do
    old = make_event("Pre-2010 org event", Time.zone.local(2005, 3, 1))
    conquest = make_event("Conquest", Time.zone.local(2023, 1, 21), event_type: 1)
    rally = make_event("Rally", Time.zone.local(2023, 12, 31, 23, 30))
    latest = make_event("Latest", Time.zone.local(2026, 1, 10))

    assert_equal 2005, Event.timeline_first_year
    assert_equal 22, Event.totalYears # 2005..2026

    placed = Event.totalYears.times.flat_map { |i| Event.timeline_events(i).pluck(:id) }
    assert_equal [old, conquest, rally, latest].map(&:id).sort, placed.sort

    assert_equal [conquest.id, rally.id], Event.timeline_events(2023 - 2005).pluck(:id)
    assert_equal [latest.id], Event.timeline_events(21, 2005).pluck(:id)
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
