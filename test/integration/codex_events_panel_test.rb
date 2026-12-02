require "test_helper"
require_relative "../support/giveaway_test_helper"

# The Codex timeline's event pull-out panel (CodexEventsController): details, the New event /
# series wizard, edit tabs, series editing, delete, and who may do what.
class CodexEventsPanelTest < GiveawayIntegrationTestCase
  FRAME = { "Turbo-Frame" => "codex_event_panel" }.freeze

  setup do
    @admin = make_user("admin", user_type: 0)
    @member = make_user("member", user_type: 42)
  end

  def panel
    Nokogiri::HTML.fragment(response.body)
  end

  def event_params(**overrides)
    { kind: "event", title: "Daymar Rally", event_type: "", description: "Dusty", start_date: "2026-03-14T20:00",
      open: "1", maximum_attendees: "12", keyword_required: "SF", capture_limit: "", tournament_id: "" }.merge(overrides)
  end

  test "the wizard renders inside the panel frame with its three steps" do
    login_as(@admin)
    get new_codex_event_path, headers: FRAME
    assert_response :success
    doc = panel
    assert doc.at_css("turbo-frame#codex_event_panel form[data-mode='wizard'][action='/codex/events']")
    assert_equal %w[1 2 3], doc.css("[data-codex-event-panel-target='step']").map { |s| s["data-step"] }
    assert_equal ["What", "When", "Who"], doc.css(".enc-wizard__rail li").map { |li| li.text.gsub(/\d/, "").strip }
    assert doc.at_css("input[name='codex_event[kind]'][value='series']")
    assert_equal Codex::EventForm::MAX_SERIES_DATES.to_s, doc.at_css(".enc-rows")["data-max"]
  end

  test "an administrator creates a single event" do
    login_as(@admin)
    assert_difference -> { Event.count }, 1 do
      post codex_events_path, params: { codex_event: event_params }, headers: FRAME
    end
    assert_response :success
    event = Event.order(:id).last
    # No tz cookie: the time is read in the org zone (Toronto, EDT on Mar 14) and stored as UTC.
    assert_equal ["Daymar Rally", Time.utc(2026, 3, 15, 0), true, 12, "SF", @admin.id, nil],
                 [event.title, event.start_date, event.open, event.maximum_attendees, event.keyword_required, event.owner_id, event.event_type]
    assert_match(/\A[a-z]{5}\z/, event.staff_code)
    assert_equal event.id.to_s, panel.at_css("[data-codex-event-panel-target='saved']")["data-event-id"]
  end

  test "an administrator creates a series with more than six dates" do
    login_as(@admin)
    rows = (1..8).map { |n| { start_date: "2026-04-#{format('%02d', n)}T19:00", title: (n == 2 ? "Qualifier" : "") } }
    rows << { start_date: "", title: "" } # an untouched extra row is ignored
    assert_difference -> { Event.count } => 8, -> { EventSeries.count } => 1 do
      post codex_events_path, params: { codex_event: event_params(kind: "series", title: "Spring Rally", start_date: "",
                                                                   must_join_all: "1", series_rows: rows) }, headers: FRAME
    end
    assert_response :success
    series = EventSeries.order(:id).last
    assert_equal ["Spring Rally", true], [series.title, series.must_join_all]
    events = Event.where(event_series_id: series.id).order(:start_date)
    assert_equal ["Spring Rally 1", "Qualifier", "Spring Rally 3"], events.first(3).map(&:title)
    assert events.all? { |e| e.owner_id == @admin.id && e.maximum_attendees == 12 && e.keyword_required == "SF" }
  end

  test "validation errors re-render the wizard in the panel, keeping the input" do
    login_as(@admin)
    assert_no_difference -> { Event.count } do
      post codex_events_path, params: { codex_event: event_params(title: "", description: "Keep me") }, headers: FRAME
    end
    assert_response :unprocessable_entity
    doc = panel
    assert doc.at_css("turbo-frame#codex_event_panel form[data-mode='wizard'][data-initial-step='1']")
    assert doc.at_css(".enc-field.has-error #codex_event_title")
    assert_match "Title can't be blank", doc.text
    assert_equal "Keep me", doc.at_css("#codex_event_description").text.strip
    assert_equal "2026-03-14T20:00", doc.at_css("#codex_event_start_date")["value"]
  end

  test "a series row without a date is an error on step 2" do
    login_as(@admin)
    post codex_events_path, params: { codex_event: event_params(kind: "series", series_rows: [{ start_date: "", title: "No date" }]) },
                            headers: FRAME
    assert_response :unprocessable_entity
    doc = panel
    assert doc.at_css("form[data-initial-step='2']")
    assert doc.at_css(".enc-row.has-error")
    assert_match "needs a date", doc.text
  end

  test "only administrators can create" do
    login_as(@member)
    get new_codex_event_path, headers: FRAME
    assert_response :forbidden
    assert_no_difference -> { Event.count } do
      post codex_events_path, params: { codex_event: event_params }, headers: FRAME
    end
    assert_response :forbidden
    assert_match "Only an administrator", panel.text
  end

  test "the details panel shows the event and its attendees; managers get Edit and Delete" do
    event = Event.create!(title: "Rally", start_date: 1.month.from_now, open: true, maximum_attendees: 5, owner_id: @admin.id,
                          description: "Bring fuel")
    EventUser.create!(user: @member, event: event, ship_fid: "042")

    login_as(@member)
    get codex_event_path(event), headers: FRAME
    assert_response :success
    doc = panel
    assert_equal "Rally", doc.at_css(".enc-panel__heading").text
    assert_match "Attendees (1)", doc.text
    assert_match "1 / 5 ships", doc.at_css(".enc-facts").text
    assert_includes doc.css(".enc-listbox--attendees td").map { |td| td.text.strip }, @member.username
    assert doc.at_css("a[href='/leave_event?event_id=#{event.id}'][data-turbo-frame='_top']"), "member can leave"
    assert_nil doc.at_css("a[href='/codex/events/#{event.id}/edit']"), "members can't edit"

    login_as(@admin)
    get codex_event_path(event), headers: FRAME
    doc = panel
    assert doc.at_css("a[href='/codex/events/#{event.id}/edit']")
    assert doc.at_css(".enc-confirm[hidden] form[action='/codex/events/#{event.id}'] input[name='_method'][value='delete']"),
           "delete asks inside the panel"
  end

  test "editing uses tabs; the owner can save, others are refused" do
    owner = make_user("owner", user_type: 42)
    event = Event.create!(title: "Old title", start_date: Time.utc(2026, 5, 1, 18), owner_id: owner.id, open: false)

    login_as(owner)
    get edit_codex_event_path(event), headers: FRAME
    assert_response :success
    doc = panel
    assert_equal %w[what when who], doc.css("[data-codex-event-panel-target='tab']").map { |t| t["data-tab"] }
    assert_equal "Old title", doc.at_css("#codex_event_title")["value"]
    assert_equal "2026-05-01T14:00", doc.at_css("#codex_event_start_date")["value"], "18:00 UTC shown as 2 PM EDT"

    patch codex_event_path(event), params: { codex_event: event_params(title: "New title", start_date: "2026-05-02T19:30", open: "1") }, headers: FRAME
    assert_response :success
    event.reload
    assert_equal ["New title", Time.utc(2026, 5, 2, 23, 30), true], [event.title, event.start_date, event.open]

    patch codex_event_path(event), params: { codex_event: event_params(title: "") }, headers: FRAME
    assert_response :unprocessable_entity
    assert panel.at_css("form[data-mode='tabs'][data-initial-tab='what'] .has-error #codex_event_title")

    login_as(@member)
    patch codex_event_path(event), params: { codex_event: event_params(title: "Hijack") }, headers: FRAME
    assert_response :forbidden
    assert_equal "New title", event.reload.title
  end

  test "deleting an event" do
    event = Event.create!(title: "Gone soon", start_date: 1.week.from_now, owner_id: @admin.id)
    login_as(@member)
    delete codex_event_path(event), headers: FRAME
    assert_response :forbidden
    login_as(@admin)
    assert_difference -> { Event.count }, -1 do
      delete codex_event_path(event), headers: FRAME
    end
    assert_response :success
  end

  test "editing a series lists its events and saves the title" do
    series = EventSeries.create!(title: "Cup", must_join_all: true)
    first = Event.create!(title: "Cup 1", start_date: Time.utc(2026, 6, 1, 18), owner_id: @admin.id, event_series_id: series.id)
    Event.create!(title: "Cup 2", start_date: Time.utc(2026, 6, 8, 18), owner_id: @admin.id, event_series_id: series.id)

    login_as(@admin)
    get codex_edit_event_series_path(series), headers: FRAME
    assert_response :success
    assert_equal ["Cup 1", "Cup 2"], panel.css(".enc-listbox--events .enc-listbox__name").map(&:text)
    assert panel.at_css("a[href='/codex/events/#{first.id}/edit']")

    patch codex_event_series_path(series), params: { event_series: { title: "Summer Cup", must_join_all: "0" } }, headers: FRAME
    assert_response :success
    assert_equal ["Summer Cup", false], [series.reload.title, series.must_join_all]

    patch codex_event_series_path(series), params: { event_series: { title: " ", must_join_all: "1" } }, headers: FRAME
    assert_response :unprocessable_entity
    assert panel.at_css(".has-error #event_series_title")

    login_as(@member)
    get codex_edit_event_series_path(series), headers: FRAME
    assert_response :forbidden
  end

  test "signed-out visitors get a sign-in message" do
    get codex_event_path(Event.create!(title: "X", start_date: Time.current)), headers: FRAME
    assert_response :unauthorized
  end
end
