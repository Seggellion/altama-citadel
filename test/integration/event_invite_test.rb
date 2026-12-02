require "test_helper"
require_relative "../support/giveaway_test_helper"

# The event invite page (/invite/:id) and joining from it (POST /event_join). In production any
# exception here becomes a blank page (ApplicationController rescue_from), so the failure paths
# must redirect with a message instead of raising.
class EventInviteTest < GiveawayIntegrationTestCase
  setup do
    @host = make_user("host", rsi_username: "HostPilot")
    @guest = make_user("guest", rsi_username: "GuestPilot")
    @ship = Ship.create!(model: "Starfarer Gemini")
    @event = Event.create!(title: "Desert Convoy Run", owner_id: @host.id, start_date: 3.days.from_now,
                           maximum_attendees: 4, keyword_required: "SF", description: "Haul across Daymar.")
  end

  def join(user, event = @event, ship_name: "Desert Rose")
    usership = Usership.create!(user_id: user.id, ship_id: @ship.id, ship_name: ship_name, model: @ship.model, fid: "SF#{user.id}")
    event_user = EventUser.create!(user_id: user.id, event_id: event.id, usership_id: usership.id, ship_fid: usership.fid)
    EventShip.create!(event_user_id: event_user.id, usership_id: usership.id, event_id: event.id,
                      ship_fid: usership.fid, ship: @ship.model, ship_name: ship_name)
  end

  def join_params(ship_id: @ship.id, ship_name: "Night Hauler", event: @event)
    { ship_id: ship_id, event_user: { event_id: event.id, rsi_username: "GuestPilot", ship_name: ship_name } }
  end

  test "signed out visitors are sent to Discord sign-in and remembered for the redirect back" do
    get invite_path(id: @event.id)
    assert_response :success
    assert_includes response.body, "discord_oauth"
    assert_equal @event.id.to_s, session[:event_id_for_signup].to_s
  end

  test "signed-out link unfurlers get share tags with the event details" do
    join(@host)
    get invite_path(id: @event.id), headers: { "User-Agent" => "Mozilla/5.0 (compatible; Discordbot/2.0)" }
    doc = Nokogiri::HTML(response.body)
    meta = ->(attr, key) { doc.at_css("meta[#{attr}='#{key}']")&.[]("content") }
    assert_equal "Invitation: Desert Convoy Run", meta.("property", "og:title")
    desc = meta.("property", "og:description")
    assert_includes desc, "Hosted by HostPilot"
    assert_includes desc, @event.start_date.utc.strftime("%H:%M UTC")
    assert_includes desc, "3 of 4 seats open"
    assert_includes desc, "Haul across Daymar."
    assert_match %r{\Ahttp://[^/]+/assets/invite_convoy-\h+\.png\z}, meta.("property", "og:image")
    assert_equal "summary_large_image", meta.("name", "twitter:card")
    assert_equal "#000080", meta.("name", "theme-color")
    assert_includes doc.at_css("title").text, "Desert Convoy Run"
    assert doc.at_css("#discord_oauth"), "still redirects people to Discord sign-in"
  end

  # Signing in from an invite link skips the boot screen, so there is no TaskManager yet.
  # Closing the invite (to the desktop) must boot the user up, not show the BSOD.
  test "closing the invite without a TaskManager boots the user up instead of the BSOD" do
    host! "ctd.example.com"
    login_as(@guest)
    assert_nil TaskManager.find_by(user_id: @guest.id)
    get invite_path(id: @event.id)
    close_href = Nokogiri::HTML(response.body).at_css(".w95-titlebar a.w95-close")["href"]
    get close_href
    assert_redirected_to bootup_path
    get bootup_path
    assert_response :success
    assert TaskManager.find_by(user_id: @guest.id)
    get close_href
    assert_response :success
  end

  test "signed-out requests that need a TaskManager still get the BSOD" do
    host! "ctd.example.com"
    get codex_timeline_path
    assert_redirected_to bsod_path
  end

  test "join-crew sign-in redirects render without invite tags" do
    get join_crew_path("HostPilot")
    assert_response :success
    assert_nil Nokogiri::HTML(response.body).at_css("meta[property='og:title']")
  end

  test "shows the event, host, seats, roster and the sign-up form" do
    host_ship = join(@host)
    EventShipCrew.create!(user: make_user("crew", rsi_username: "CrewPilot"), event_ship: host_ship, role: "Engineer")
    login_as(@guest)

    get invite_path(id: @event.id)
    assert_response :success
    doc = Nokogiri::HTML(response.body)
    assert_includes doc.at_css(".invite-title").text, "Desert Convoy Run"
    assert_includes doc.at_css(".invite-details").text, "HostPilot"
    assert_includes doc.at_css(".invite-details").text, "2 of 4 filled"
    roster = doc.at_css(".invite-roster").text
    assert_includes roster, "HostPilot"
    assert_includes roster, "CrewPilot"
    assert_includes roster, "Engineer"
    assert doc.at_css("form.invite-form select[name=ship_id] option[value='#{@ship.id}']")
    assert_includes doc.at_css(".invite-briefing").text, "Haul across Daymar."
  end

  test "a viewer already on the roster sees a confirmation instead of the form" do
    join(@guest)
    login_as(@guest)
    get invite_path(id: @event.id)
    doc = Nokogiri::HTML(response.body)
    assert_nil doc.at_css("form.invite-form")
    assert_includes doc.at_css(".invite-signup").text, "You're on the roster"
    assert doc.at_css(".invite-roster tr.invite-me")
  end

  test "started and full events close sign-ups" do
    login_as(@guest)
    @event.update!(start_date: 1.hour.ago)
    get invite_path(id: @event.id)
    assert_includes response.body, "already started"
    assert_nil Nokogiri::HTML(response.body).at_css("form.invite-form")

    @event.update!(start_date: 2.days.from_now, maximum_attendees: 1)
    join(@host)
    get invite_path(id: @event.id)
    assert_includes response.body, "seats are taken"
  end

  test "an unknown event shows a not-found window instead of a blank page" do
    login_as(@guest)
    get invite_path(id: 0)
    assert_response :not_found
    assert_includes response.body, "can't be found"
  end

  test "joining adds the viewer to the roster and comes back to the invite" do
    login_as(@guest)
    assert_difference -> { EventUser.where(event_id: @event.id).count } => 1, -> { EventShip.count } => 1 do
      post event_join_path, params: join_params
    end
    assert_redirected_to invite_path(id: @event.id)
    follow_redirect!
    assert_includes response.body, "See you at Desert Convoy Run"
    assert_includes response.body, "Night Hauler"
  end

  test "joining twice, an ineligible ship or a full event redirects back without raising" do
    login_as(@guest)
    join(@guest)
    assert_no_difference -> { EventUser.count } do
      post event_join_path, params: join_params
    end
    assert_redirected_to invite_path(id: @event.id)
    assert_equal "You're already on the roster.", flash[:notice]

    other = Event.create!(title: "Other", owner_id: @host.id, start_date: 1.day.from_now, keyword_required: "SF", maximum_attendees: 5)
    other_ship = Ship.create!(model: "Cutlass Black")
    post event_join_path, params: join_params(ship_id: other_ship.id, event: other)
    assert_equal "Pick a ship model this event accepts.", flash[:alert]

    other.update!(maximum_attendees: 1)
    join(@host, other)
    post event_join_path, params: join_params(event: other)
    assert_equal "This event is full.", flash[:alert]
  end

  test "must-join-all series sign the captain up for every event in the series" do
    series = EventSeries.create!(title: "Daymar Rally", must_join_all: true)
    first = Event.create!(title: "Leg 1", start_date: 1.day.from_now, event_series_id: series.id, keyword_required: "SF")
    second = Event.create!(title: "Leg 2", start_date: 2.days.from_now, event_series_id: series.id, keyword_required: "SF")
    login_as(@guest)
    post event_join_path, params: join_params(event: first)
    assert_equal [first.id, second.id].sort, EventUser.where(user_id: @guest.id).pluck(:event_id).sort
  end
end
