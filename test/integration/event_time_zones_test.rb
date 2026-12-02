require "test_helper"
require_relative "../support/giveaway_test_helper"

# Event times are typed and shown in the viewer's time zone (the `tz` cookie set by the layout
# from the browser) and stored as UTC.
class EventTimeZonesTest < GiveawayIntegrationTestCase
  FRAME = { "Turbo-Frame" => "codex_event_panel" }.freeze

  setup do
    host! "ctd.example.com"
    @admin = make_user("admin", user_type: 0)
    TaskManager.create!(user: @admin)
    login_as(@admin)
  end

  def wizard_params(start, zone)
    { codex_event: { kind: "event", title: "Rally", start_date: start, time_zone: zone, open: "1" } }
  end

  test "a Los Angeles admin typing 8 PM stores 04:00 UTC and sees 8:00 PM PST" do
    cookies["tz"] = "America/Los_Angeles"
    get new_codex_event_path, headers: FRAME
    assert_match "Los Angeles (P", response.body, "the form names the zone"
    assert_select "input[name='codex_event[time_zone]'][value='America/Los_Angeles']"

    post codex_events_path, params: wizard_params("2027-01-10T20:00", "America/Los_Angeles"), headers: FRAME
    event = Event.order(:id).last
    assert_equal Time.utc(2027, 1, 11, 4), event.start_date

    get codex_event_path(event), headers: FRAME
    assert_match "Jan 10, 2957 · 8:00 PM PST", response.body
    assert_match "Sun, Jan 10, 2027 · 8:00 PM PST", response.body
    assert_match "04:00 UTC", response.body
    assert_select "time[datetime='2027-01-11T04:00:00Z'][data-local]"
  end

  test "the same event shows in each viewer's own zone" do
    event = Event.create!(title: "Rally", start_date: Time.utc(2027, 1, 11, 4), owner_id: @admin.id)
    cookies["tz"] = "Europe/London"
    get codex_event_path(event), headers: FRAME
    assert_match "Mon, Jan 11, 2027 · 4:00 AM GMT", response.body
    cookies["tz"] = "America/Toronto"
    get codex_event_path(event), headers: FRAME
    assert_match "Sun, Jan 10, 2027 · 11:00 PM EST", response.body
  end

  test "an invalid tz cookie falls back to Pacific (the org zone)" do
    event = Event.create!(title: "Rally", start_date: Time.utc(2027, 1, 11, 4), owner_id: @admin.id)
    cookies["tz"] = "Mars/Olympus_Mons"
    get codex_event_path(event), headers: FRAME
    assert_match "Sun, Jan 10, 2027 · 9:00 PM MST", response.body # America/Vancouver, UTC-7
  end

  test "editing pre-fills the viewer's wall-clock time and saving it unchanged keeps the instant" do
    cookies["tz"] = "America/Los_Angeles"
    event = Event.create!(title: "Rally", start_date: Time.utc(2027, 7, 11, 3), owner_id: @admin.id, open: true) # 8 PM PDT
    get edit_codex_event_path(event), headers: FRAME
    assert_select "#codex_event_start_date[value='2027-07-10T20:00']"
    patch codex_event_path(event), params: wizard_params("2027-07-10T20:00", "America/Los_Angeles"), headers: FRAME
    assert_equal Time.utc(2027, 7, 11, 3), event.reload.start_date
  end

  test "series dates are read in the submitted zone" do
    post codex_events_path, headers: FRAME, params: { codex_event: {
      kind: "series", title: "Cup", time_zone: "Europe/London", open: "1", must_join_all: "1",
      series_rows: [{ start_date: "2027-01-10T20:00", title: "" }, { start_date: "2027-07-10T20:00", title: "" }]
    } }
    assert_equal [Time.utc(2027, 1, 10, 20), Time.utc(2027, 7, 10, 19)], Event.order(:start_date).last(2).map(&:start_date)
  end

  test "the ConQuest / events form reads the time in the viewer's zone" do
    cookies["tz"] = "America/Toronto"
    post events_path, params: { event: { title: "Conquest", start_date: "2027-01-10T20:00", event_type: "1" } }
    assert_equal Time.utc(2027, 1, 11, 1), Event.order(:id).last.start_date
  end

  test "the invite page shows the viewer's zone; its link preview shows the org zone and UTC" do
    event = Event.create!(title: "Rally", start_date: Time.utc(2027, 1, 11, 4), owner_id: @admin.id, open: true)
    cookies["tz"] = "Europe/London"
    get invite_path(id: event.id)
    assert_response :success
    assert_match "Mon, Jan 11, 2027 · 4:00 AM GMT", response.body
    assert_match "04:00 UTC", response.body
    assert_select "meta[name='twitter:data1'][content=?]", "Sun, Jan 10, 2027 · 9:00 PM MST (04:00 UTC)"
    assert_no_match(/\d{2}:\d{2} UTC\)?"? data-event-invite-target="localDate"/, response.body)
  end

  test "the layout tells the browser which zone the page was rendered for" do
    cookies["tz"] = "America/Los_Angeles"
    get invite_path(id: Event.create!(title: "X", start_date: Time.utc(2027, 1, 1), owner_id: @admin.id).id)
    assert_select "meta[name='viewer-time-zone'][content='America/Los_Angeles'][data-get='true']"
  end

  test "timeline years follow the viewer's zone" do
    event = Event.create!(title: "NYE", start_date: Time.utc(2027, 1, 1, 5), owner_id: @admin.id) # Dec 31, 9 PM Los Angeles
    los_angeles = Codex::Timeline.new(zone: Codex::EventTime.zone_for("America/Los_Angeles"))
    london = Codex::Timeline.new(zone: Codex::EventTime.zone_for("Europe/London"))
    assert_equal 2956, los_angeles.org_event_year(event)
    assert_match "Dec 31, 2956 · 9:00 PM PST", los_angeles.org_event_date_label(event)
    assert_equal 2957, london.org_event_year(event)
    assert_match "Jan 1, 2957 · 5:00 AM GMT", london.org_event_date_label(event)
  end
end
