require "test_helper"
require_relative "../support/giveaway_test_helper"

# Who may create, change and delete org events through the older endpoints (EventsController,
# EventSeriesController, ConquestController). Rules live in EventPermissions:
# administrators create; administrators and the event's owner edit, open/close and delete.
class EventPermissionsTest < GiveawayIntegrationTestCase
  setup do
    host! "ctd.example.com" # the app's root URL lives on the ctd subdomain
    @admin = with_task_manager(make_user("admin", user_type: 0))
    @member = with_task_manager(make_user("member", user_type: 42))
    @owner = with_task_manager(make_user("owner", user_type: 42))
    @event = Event.create!(title: "Owned", start_date: 1.week.from_now, owner_id: @owner.id, open: false)
  end

  def with_task_manager(user)
    TaskManager.create!(user: user)
    user
  end

  def event_params(**extra)
    { event: { title: "New", start_date: "2026-08-01T20:00", event_type: "", description: "d" }.merge(extra) }
  end

  def assert_rejected
    assert_redirected_to root_path
    assert_equal "You are not authorized to perform this action.", flash[:alert]
  end

  # ---- signed out ------------------------------------------------------------------------------

  test "signed-out visitors can't create, change or delete events or series" do
    assert_no_difference -> { Event.count } do
      post events_path, params: event_params
      post event_series_index_path, params: { event_series: { title: "S", start_date_0: "2026-08-01T20:00", start_date_1: "2026-08-02T20:00" } }
    end
    patch event_path(@event), params: event_params(title: "Hacked")
    delete event_path(@event)
    patch open_event_path(event_id: @event.id)
    @event.reload
    assert_equal ["Owned", false], [@event.title, @event.open]
  end

  # ---- members ---------------------------------------------------------------------------------

  test "a member can't create events or series" do
    login_as(@member)
    assert_no_difference -> { Event.count } do
      post events_path, params: event_params
      assert_rejected
      post event_series_index_path, params: { event_series: { title: "S", start_date_0: "2026-08-01T20:00", start_date_1: "2026-08-02T20:00" } }
      assert_rejected
    end
    get new_event_path
    assert_rejected
  end

  test "a member can't change, open or delete someone else's event" do
    login_as(@member)
    patch event_path(@event), params: event_params(title: "Hacked")
    assert_rejected
    patch open_event_path(event_id: @event.id)
    assert_rejected
    assert_no_difference -> { Event.count } do
      delete event_path(@event)
    end
    assert_rejected
    @event.reload
    assert_equal ["Owned", false], [@event.title, @event.open]
  end

  test "JSON callers get 403 instead of a redirect" do
    login_as(@member)
    post events_path(format: :json), params: event_params
    assert_response :forbidden
    patch event_path(@event, format: :json), params: event_params(title: "Hacked")
    assert_response :forbidden
  end

  test "a member can still view events" do
    login_as(@member)
    get events_path(format: :json)
    assert_response :success
    assert_includes response.parsed_body.map { |e| e["title"] }, "Owned"
  end

  test "opening and closing is not a GET any more" do
    login_as(@admin)
    assert_raises(ActionController::RoutingError) { Rails.application.routes.recognize_path("/open_event", method: :get) }
  end

  # ---- owners ----------------------------------------------------------------------------------

  test "the owner can edit, open/close and delete their own event, but can't hand it to someone else" do
    login_as(@owner)
    patch event_path(@event), params: event_params(title: "Renamed", owner_id: @member.id)
    assert_redirected_to root_path
    @event.reload
    assert_equal ["Renamed", @owner.id], [@event.title, @event.owner_id], "owner_id from the form is ignored"

    patch open_event_path(event_id: @event.id)
    assert_redirected_to root_path
    assert @event.reload.open

    assert_difference -> { Event.count }, -1 do
      delete event_path(@event)
    end
  end

  test "an owner of an event in a series can edit the series; other members can't" do
    series = EventSeries.create!(title: "Cup", must_join_all: false)
    @event.update!(event_series_id: series.id)

    login_as(@member)
    patch event_series_path(series), params: { event_series: { title: "Hijacked" } }
    assert_rejected
    delete event_series_path(series)
    assert_rejected
    assert_equal "Cup", series.reload.title

    login_as(@owner)
    patch event_series_path(series), params: { event_series: { title: "Summer Cup" } }
    assert_equal "Summer Cup", series.reload.title
  end

  # ---- administrators --------------------------------------------------------------------------

  test "an administrator can create events (they own them) and manage anyone's" do
    login_as(@admin)
    assert_difference -> { Event.count }, 1 do
      post events_path, params: event_params(owner_id: @member.id)
    end
    created = Event.order(:id).last
    assert_equal @admin.id, created.owner_id, "owner is the creator, not a form field"
    assert_match(/\A[a-z]{5}\z/, created.staff_code)

    patch event_path(@event), params: event_params(title: "Admin edit")
    assert_equal "Admin edit", @event.reload.title
    patch open_event_path(event_id: @event.id)
    assert @event.reload.open
  end

  test "ConQuest: an administrator with the ConQuest app open still lands on the new event" do
    Task.create!(task_manager_id: TaskManager.find_by(user_id: @admin.id).id, name: "Conquest", view: "fullscreen")
    login_as(@admin)
    post events_path, params: event_params(title: "Conquest night", capture_limit: "3", event_type: "1")
    created = Event.order(:id).last
    assert_equal [1, 3.0], [created.event_type, created.capture_limit]
    assert_redirected_to conquest_event_path(id: created)
  end

  test "an administrator can create a series of events" do
    login_as(@admin)
    assert_difference -> { Event.count } => 3, -> { EventSeries.count } => 1 do
      post event_series_index_path, params: { event_series: {
        title: "Rally", must_join_all: "1", maximum_attendees: "8", keyword_required: "SF",
        start_date_0: "2026-08-01T20:00", title_0: "R1", start_date_1: "2026-08-08T20:00", title_1: "R2",
        start_date_2: "2026-08-15T20:00", title_2: "R3"
      } }
    end
    series = EventSeries.order(:id).last
    assert_equal %w[R1 R2 R3], Event.where(event_series_id: series.id).order(:start_date).pluck(:title)
    assert Event.where(event_series_id: series.id).all? { |e| e.owner_id == @admin.id }
  end
end
