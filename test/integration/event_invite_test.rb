require "test_helper"
require "minitest/mock"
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
    assert_includes desc, "3 of 4 captain spots open · 1 going"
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

  test "join-crew sign-in redirects carry crew share tags, not invite tags" do
    get join_crew_path("HostPilot")
    assert_response :success
    assert_includes response.body, "discord_oauth"
    assert_equal "Join / Manage HostPilot's crew", Nokogiri::HTML(response.body).at_css("meta[property='og:title']")["content"]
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
    details = doc.at_css(".invite-details").text
    assert_includes details, "1 of 4 ships", "crew don't use captain spots"
    assert_includes details, "2 total"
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
    assert_includes response.body, "captain spots are taken"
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
    assert_equal "All captain spots are taken. You can still join a ship's crew.", flash[:alert]
  end

  test "must-join-all series sign the captain up for every event in the series" do
    series = EventSeries.create!(title: "Daymar Rally", must_join_all: true)
    first = Event.create!(title: "Leg 1", start_date: 1.day.from_now, event_series_id: series.id, keyword_required: "SF")
    second = Event.create!(title: "Leg 2", start_date: 2.days.from_now, event_series_id: series.id, keyword_required: "SF")
    login_as(@guest)
    post event_join_path, params: join_params(event: first)
    assert_equal [first.id, second.id].sort, EventUser.where(user_id: @guest.id).pluck(:event_id).sort
  end

  # The event limit is on captains (ships). Crew are unlimited and join an existing ship.
  test "when every captain spot is taken, invitees can still join a ship as crew" do
    @event.update!(maximum_attendees: 1)
    host_ship = join(@host)
    login_as(@guest)

    get invite_path(id: @event.id)
    doc = Nokogiri::HTML(response.body)
    assert_includes doc.at_css(".invite-signup").text, "captain spots are taken"
    crew_form = doc.at_css("form.invite-crew-form")
    assert crew_form, "crew form is offered"
    assert crew_form.at_css("select[name='event_ship_crew[event_ship_id]'] option[value='#{host_ship.id}']")
    assert_equal "crew", doc.at_css(".invite-signup [data-controller='w95']")["data-w95-tab-value"], "crew tab opens first"

    assert_difference -> { EventShipCrew.count } => 1 do
      Codex::RsiHandle.stub(:exists?, true) do
        post event_ship_crews_path, params: { event_ship_crew: { event_ship_id: host_ship.id, role: "Engineer", rsi_username: "GuestPilot" } },
                                    headers: { "Referer" => invite_url(id: @event.id) }
      end
    end
    assert_redirected_to invite_url(id: @event.id)
    follow_redirect!
    doc = Nokogiri::HTML(response.body)
    assert_includes doc.at_css(".invite-signup").text, "Crewing as Engineer aboard HostPilot"
    assert_includes doc.at_css(".invite-details").text, "1 of 1 ships"
    assert_includes doc.at_css(".invite-details").text, "2 total"
  end

  test "a person can't be both a captain and crew, or crew on two ships, in one event" do
    host_ship = join(@host)
    other_captain = make_user("cap2", rsi_username: "OtherCap")
    other_ship = join(other_captain, ship_name: "Second")
    join(@guest)

    crew = EventShipCrew.new(user: @guest, event_ship: host_ship, role: "Pilot")
    assert_not crew.valid?
    assert_includes crew.errors.full_messages.to_sentence, "already flying your own ship"

    sailor = make_user("sailor", rsi_username: "Sailor")
    EventShipCrew.create!(user: sailor, event_ship: host_ship, role: "Pilot")
    second = EventShipCrew.new(user: sailor, event_ship: other_ship, role: "Pilot")
    assert_not second.valid?
    assert_includes second.errors.full_messages.to_sentence, "already crewing another ship"
  end

  test "crew already on the roster can't also sign up as a captain" do
    host_ship = join(@host)
    EventShipCrew.create!(user: @guest, event_ship: host_ship, role: "Pilot")
    login_as(@guest)
    assert_no_difference -> { EventUser.count } do
      post event_join_path, params: join_params
    end
    assert_equal "You're already on the roster.", flash[:notice]
  end

  test "the Codex join (event_users#create) also stops at the captain limit" do
    @event.update!(maximum_attendees: 1, open: true)
    join(@host)
    usership = Usership.create!(user_id: @guest.id, ship_id: @ship.id, ship_name: "Spare", model: @ship.model)
    login_as(@guest)
    assert_no_difference -> { EventUser.count } do
      post event_users_path, params: { event_user: { usership_id: usership.id, event_id: @event.id } }
    end
    assert_equal "All captain spots are taken. You can still join a ship's crew.", flash[:alert]
  end
  # Roster handles are what the host sends Star Citizen party invites to: they must exist on RSI.
  test "a new RSI handle is checked against the RSI site before a captain joins" do
    @guest.update_columns(rsi_username: nil)
    login_as(@guest)
    Codex::RsiHandle.stub(:exists?, false) do
      assert_no_difference -> { EventUser.count } do
        post event_join_path, params: join_params
      end
    end
    assert_match "wasn't found on the RSI site", flash[:alert]
    assert_nil @guest.reload.rsi_username

    Codex::RsiHandle.stub(:exists?, ->(handle) { handle == "GuestPilot" }) do
      post event_join_path, params: join_params
    end
    assert_equal "GuestPilot", @guest.reload.rsi_username
    assert EventUser.exists?(user_id: @guest.id, event_id: @event.id)
  end

  test "crew handles are checked on RSI unless the account already passed RSI verify" do
    host_ship = join(@host)
    login_as(@guest)
    crew_params = { event_ship_crew: { event_ship_id: host_ship.id, role: "Pilot", rsi_username: "GuestPilot" } }
    Codex::RsiHandle.stub(:exists?, false) do
      assert_no_difference -> { EventShipCrew.count } do
        post event_ship_crews_path, params: crew_params, headers: { "Referer" => invite_url(id: @event.id) }
      end
      assert_match "wasn't found on the RSI site", flash[:alert]

      @guest.update_columns(rsi_verify: true)
      assert_difference -> { EventShipCrew.count } => 1 do
        post event_ship_crews_path, params: crew_params, headers: { "Referer" => invite_url(id: @event.id) }
      end
    end
    get invite_path(id: @event.id)
    assert Nokogiri::HTML(response.body).at_css(".invite-roster .invite-crew-row .invite-verified"), "verified mark on the roster"
  end

  # ---- Series: schedule navigation, past dates, moving on to the next event ----

  def rally_series(must_join_all: false)
    series = EventSeries.create!(title: "Daymar Rally", must_join_all: must_join_all)
    legs = [-1.day, 1.day, 2.days].each_with_index.map do |offset, i|
      Event.create!(title: "Leg #{i + 1}", start_date: Time.current + offset, event_series_id: series.id,
                    keyword_required: "SF", owner_id: @host.id)
    end
    [series, *legs]
  end

  test "the Briefing schedule rows link to each event's invite, past ones without moving on" do
    _series, past, current, upcoming = rally_series
    login_as(@guest)
    get invite_path(id: current.id)
    rows = Nokogiri::HTML(response.body).css(".invite-series li")
    assert_equal 3, rows.size
    assert_equal invite_path(id: past.id, past: 1), rows[0].at_css("a.invite-series-link")["href"]
    assert_includes rows[0]["class"], "past"
    assert_equal invite_path(id: current.id), rows[1].at_css("a.invite-series-link")["href"]
    assert_equal "page", rows[1].at_css("a")["aria-current"]
    assert_equal invite_path(id: upcoming.id), rows[2].at_css("a.invite-series-link")["href"]

    get rows[0].at_css("a")["href"]
    assert_response :success, "a past event opened from the schedule stays put"
    assert_includes response.body, "already started"
  end

  test "two hours after an event in a series starts, its invite moves on to the next event" do
    _series, past, current, _upcoming = rally_series
    login_as(@guest)
    get invite_path(id: past.id)
    assert_redirected_to invite_path(id: current.id)
    follow_redirect!
    assert_includes flash[:notice], "Leg 1 has ended"

    past.update!(start_date: 1.hour.ago)
    get invite_path(id: past.id)
    assert_response :success, "still inside the two-hour window"
    page = Nokogiri::HTML(response.body).at_css("#invite-page")
    assert_equal (past.start_date + 2.hours).utc.iso8601, page["data-event-invite-move-on-at-value"]
    assert_equal invite_path(id: current.id), page["data-event-invite-next-url-value"]

    # The last event in a series has nowhere to go.
    lone = Event.create!(title: "Solo", start_date: 1.day.ago)
    get invite_path(id: lone.id)
    assert_response :success
    assert_nil Nokogiri::HTML(response.body).at_css("#invite-page")["data-event-invite-move-on-at-value"]
  end

  test "must-join-all series never sign captains up for dates already past" do
    _series, past, current, upcoming = rally_series(must_join_all: true)
    @ship.update!(model: "Starfarer Gemini")
    login_as(@guest)
    post event_join_path, params: join_params(event: current)
    assert_equal [current.id, upcoming.id].sort, EventUser.where(user_id: @guest.id).pluck(:event_id).sort
    assert_not EventUser.exists?(user_id: @guest.id, event_id: past.id)
  end

  # ---- Crew follow their captain through the series ----

  def crew_params(ship, role: "Engineer")
    { event_ship_crew: { event_ship_id: ship.id, role: role, rsi_username: "GuestPilot" } }
  end

  test "joining a captain's crew boards their ship on every upcoming event in the series" do
    _series, past, current, upcoming = rally_series(must_join_all: true)
    past_ship, current_ship, upcoming_ship = [past, current, upcoming].map { |event| join(@host, event) }
    other = make_user("other", rsi_username: "OtherPilot")
    EventShipCrew.create!(user: other, event_ship: upcoming_ship, role: "Engineer")
    login_as(@guest)

    post event_ship_crews_path, params: crew_params(current_ship)
    assert_includes flash[:notice], "1 more event"
    assert EventShipCrew.exists?(user_id: @guest.id, event_ship_id: current_ship.id)
    later = EventShipCrew.find_by(user_id: @guest.id, event_ship_id: upcoming_ship.id)
    assert later, "follows the captain to the next event"
    assert_equal "Pilot", later.role, "Engineer is taken there, so the first free role"
    assert_not EventShipCrew.exists?(user_id: @guest.id, event_ship_id: past_ship.id), "past events are left alone"

    delete event_ship_crew_path(EventShipCrew.find_by(user_id: @guest.id, event_ship_id: current_ship.id))
    assert_includes flash[:notice], "1 more event"
    assert_not EventShipCrew.exists?(user_id: @guest.id)
  end

  test "crew already flying their own ship on a later event stay a captain there" do
    _series, _past, current, upcoming = rally_series
    current_ship = join(@host, current)
    join(@host, upcoming)
    join(@guest, upcoming, ship_name: "Own Ship")
    login_as(@guest)
    post event_ship_crews_path, params: crew_params(current_ship)
    assert_equal "Welcome aboard!", flash[:notice]
    assert_equal 1, EventShipCrew.where(user_id: @guest.id).count
  end

  test "sync_series_crew brings existing crew onto the captain's upcoming series ships" do
    _series, past, current, upcoming = rally_series(must_join_all: true)
    past_ship, current_ship, upcoming_ship = [past, current, upcoming].map { |event| join(@host, event) }
    EventShipCrew.create!(user: @guest, event_ship: past_ship, role: "Pilot")

    created = Codex::SeriesCrew.sync_all!
    assert_equal [current_ship.id, upcoming_ship.id].sort, created.map(&:event_ship_id).sort
    assert_equal %w[Pilot Pilot], created.map(&:role)
    assert_empty Codex::SeriesCrew.sync_all!, "safe to run again"
  end

  test "captains and crew can't join a past event in a series" do
    _series, past, _current, _upcoming = rally_series
    host_ship = join(@host, past)
    login_as(@guest)
    post event_join_path, params: join_params(event: past)
    assert_equal "This event has already started.", flash[:alert]
    post event_ship_crews_path, params: { event_ship_crew: { event_ship_id: host_ship.id, role: "Engineer", rsi_username: "GuestPilot" } }
    assert_equal "This event has already started.", flash[:alert]
    assert_not EventShipCrew.exists?(user_id: @guest.id)
  end
end
