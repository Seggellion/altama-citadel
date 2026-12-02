require "test_helper"
require "minitest/mock"
require_relative "../support/giveaway_test_helper"

# Changing your mind after signing up: captains retire (DELETE /event_leave), crew leave their ship
# (DELETE /event_ship_crews/:id), and the invite goes back to the default sign-up form.
# Captain joins reuse the captain's named ship, so one ship collects its event history.
class EventLeaveTest < GiveawayIntegrationTestCase
  setup do
    @host = make_user("host", rsi_username: "HostPilot")
    @guest = make_user("guest", rsi_username: "GuestPilot")
    @ship = Ship.create!(model: "Starfarer Gemini")
    @event = Event.create!(title: "Desert Convoy Run", owner_id: @host.id, start_date: 3.days.from_now,
                           maximum_attendees: 4, keyword_required: "SF")
  end

  def join_params(ship_name: "Night Hauler", event: @event)
    { ship_id: @ship.id, event_user: { event_id: event.id, rsi_username: "GuestPilot", ship_name: ship_name } }
  end

  def page
    Nokogiri::HTML(response.body)
  end

  test "a captain can retire, which frees the spot, removes their crew and keeps the ship" do
    login_as(@host)
    post event_join_path, params: join_params(ship_name: "Desert Rose")
    usership = Usership.find_by!(user_id: @host.id)
    event_ship = EventShip.find_by!(event_id: @event.id)
    EventShipCrew.create!(user: make_user("crew", rsi_username: "CrewPilot"), event_ship: event_ship, role: "Engineer")
    karma = @host.reload.karma

    get invite_path(id: @event.id)
    retire = page.at_css(".invite-signup form[action='#{event_leave_path(event_id: @event.id)}']")
    assert retire, "a Retire captaincy button"
    assert_includes retire["data-turbo-confirm"], "1 crew member will lose their places"

    delete event_leave_path(event_id: @event.id), headers: { "HTTP_REFERER" => invite_url(id: @event.id) }
    assert_redirected_to invite_url(id: @event.id)
    assert_match(/retired as captain/, flash[:notice])
    assert_match(/1 crew lost their places/, flash[:notice])
    assert_not EventUser.exists?(user_id: @host.id, event_id: @event.id)
    assert_not EventShip.exists?(event_ship.id)
    assert_equal 0, EventShipCrew.count
    assert Usership.exists?(usership.id), "the ship stays in the hangar"
    assert_equal karma - 200, @host.reload.karma

    follow_redirect!
    assert page.at_css("form.invite-form select[name=ship_id]"), "back to the default captain form"
  end

  test "retiring only touches the captain's own ship" do
    other = make_user("cap2", rsi_username: "OtherCap")
    login_as(other)
    post event_join_path, params: join_params(ship_name: "Dune Whale")
    login_as(@host)
    post event_join_path, params: join_params(ship_name: "Desert Rose")

    delete event_leave_path(event_id: @event.id)
    assert_equal ["Dune Whale"], EventShip.where(event_id: @event.id).pluck(:ship_name)
    assert EventUser.exists?(user_id: other.id, event_id: @event.id)
  end

  test "the old Codex leave link also removes only the captain's own ship" do
    other = make_user("cap2", rsi_username: "OtherCap")
    login_as(other)
    post event_join_path, params: join_params(ship_name: "Dune Whale")
    login_as(@host)
    post event_join_path, params: join_params(ship_name: "Desert Rose")

    get leave_event_path(event_id: @event.id)
    assert_equal ["Dune Whale"], EventShip.where(event_id: @event.id).pluck(:ship_name)
  end

  test "retiring from a must-join-all series leaves every event in it" do
    series = EventSeries.create!(title: "Daymar Rally", must_join_all: true)
    first = Event.create!(title: "Leg 1", start_date: 1.day.from_now, event_series_id: series.id, keyword_required: "SF")
    second = Event.create!(title: "Leg 2", start_date: 2.days.from_now, event_series_id: series.id, keyword_required: "SF")
    login_as(@guest)
    post event_join_path, params: join_params(event: first)
    assert_equal 2, EventUser.where(user_id: @guest.id).count

    get invite_path(id: first.id)
    assert_includes page.at_css(".invite-signup form[action^='/event_leave']")["data-turbo-confirm"], "rest of the series"
    delete event_leave_path(event_id: second.id)
    assert_equal 0, EventUser.where(user_id: @guest.id).count
    assert_match(/2 events in this series/, flash[:notice])
  end

  test "you can't retire from an event that has started" do
    login_as(@guest)
    post event_join_path, params: join_params
    @event.update_columns(start_date: 1.hour.ago)
    delete event_leave_path(event_id: @event.id)
    assert_match(/already started/, flash[:alert])
    assert EventUser.exists?(user_id: @guest.id, event_id: @event.id)
  end

  test "crew can leave from the invite and get the captain form back" do
    login_as(@host)
    post event_join_path, params: join_params(ship_name: "Desert Rose")
    login_as(@guest)
    Codex::RsiHandle.stub(:exists?, true) do
      post event_ship_crews_path, params: { event_ship_crew: { event_ship_id: EventShip.last.id, role: "Pilot", rsi_username: "GuestPilot" } },
                                  headers: { "HTTP_REFERER" => invite_url(id: @event.id) }
    end
    follow_redirect!
    leave = page.at_css(".invite-signup form input[name=_method][value=delete]")&.ancestors("form")&.first
    assert leave, "a Leave crew button"
    assert_includes leave.text + leave.at_css("[type=submit]")["value"].to_s, "Leave crew"

    delete leave["action"], headers: { "HTTP_REFERER" => invite_url(id: @event.id) }
    follow_redirect!
    assert_equal 0, EventShipCrew.count
    assert page.at_css("form.invite-form select[name=ship_id]"), "the default sign-up form is back"
    post event_join_path, params: join_params
    assert EventUser.exists?(user_id: @guest.id, event_id: @event.id), "and they can now sign up as captain"
  end

  test "a captain's named ship is reused across events, ignoring case and spacing" do
    second = Event.create!(title: "Kudre Ore Escort", owner_id: @host.id, start_date: 5.days.from_now, keyword_required: "SF")
    login_as(@guest)
    post event_join_path, params: join_params(ship_name: "Night Hauler")
    post event_join_path, params: join_params(ship_name: "  night  hauler ", event: second)

    userships = Usership.where(user_id: @guest.id)
    assert_equal 1, userships.count
    assert_equal 2, userships.first.event_ships.count, "one ship, two events of history"
    assert_equal "Night Hauler", userships.first.ship_name

    third = Event.create!(title: "Third", owner_id: @host.id, start_date: 6.days.from_now, keyword_required: "SF")
    post event_join_path, params: join_params(ship_name: "Dune Whale", event: third)
    assert_equal 2, Usership.where(user_id: @guest.id).count, "a new name is a new ship"
  end

  test "with older duplicates, the ship with the most history is reused" do
    old_a = Usership.create!(user_id: @guest.id, ship_id: @ship.id, ship_name: "Night Hauler", model: @ship.model)
    old_b = Usership.create!(user_id: @guest.id, ship_id: @ship.id, ship_name: "night hauler", model: @ship.model)
    past = Event.create!(title: "Past", start_date: 3.days.ago)
    EventShip.create!(usership_id: old_b.id, event_id: past.id, ship_name: "night hauler")
    login_as(@guest)

    get invite_path(id: @event.id)
    assert page.at_css("datalist#invite_my_ships option[value='Night Hauler']"), "existing names are suggested"
    post event_join_path, params: join_params(ship_name: "Night Hauler")
    assert_equal old_b.id, EventShip.find_by(event_id: @event.id).usership_id
    assert_equal 2, Usership.where(user_id: @guest.id).count, "no new ship, and nothing merged"
    assert Usership.exists?(old_a.id)
  end

  test "on the join crew page a captain elsewhere in the event can retire to crew instead" do
    login_as(@host)
    post event_join_path, params: join_params(ship_name: "Desert Rose")
    login_as(@guest)
    post event_join_path, params: join_params
    host_ship = EventShip.joins(:usership).find_by(userships: { user_id: @host.id })

    get join_crew_path("HostPilot")
    card = page.at_css("#crew-ship-#{host_ship.id}")
    assert_includes card.text, "Retire as captain to crew here"
    assert card.at_css("form[action='#{event_leave_path(event_id: @event.id)}']")
  end
end
