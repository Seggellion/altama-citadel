require "test_helper"
require "minitest/mock"
require_relative "../support/giveaway_test_helper"

# The join-crew page (/join_crew/:rsi_handle): a captain's ships on upcoming events, which anyone
# can board as crew. Boarding goes through event_ship_crews#create, which checks the RSI handle.
class JoinCrewTest < GiveawayIntegrationTestCase
  setup do
    @host = make_user("host", rsi_username: "HostPilot")
    @guest = make_user("guest", rsi_username: "GuestPilot")
    @ship = Ship.create!(model: "Starfarer Gemini")
    @event = Event.create!(title: "Desert Convoy Run", owner_id: @host.id, start_date: 3.days.from_now, maximum_attendees: 4)
    @host_ship = join(@host)
  end

  def join(user, event = @event, ship_name: "Desert Rose")
    usership = Usership.create!(user_id: user.id, ship_id: @ship.id, ship_name: ship_name, model: @ship.model, fid: "SF#{user.id}")
    event_user = EventUser.create!(user_id: user.id, event_id: event.id, usership_id: usership.id, ship_fid: usership.fid)
    EventShip.create!(event_user_id: event_user.id, usership_id: usership.id, event_id: event.id,
                      ship_fid: usership.fid, ship: @ship.model, ship_name: ship_name)
  end

  def page
    Nokogiri::HTML(response.body)
  end

  test "signed out visitors are sent to Discord and remembered for the redirect back" do
    get join_crew_path("HostPilot")
    assert_includes response.body, "discord_oauth"
    assert_equal "HostPilot", session[:captain]
  end

  test "share links unfurl with the next event, time, captain, ship and open stations" do
    EventShipCrew.create!(user: make_user("crew", rsi_username: "CrewPilot"), event_ship: @host_ship, role: "Engineer")
    get join_crew_path("HostPilot"), headers: { "User-Agent" => "Mozilla/5.0 (compatible; Discordbot/2.0)" }
    meta = ->(attr, key) { page.at_css("meta[#{attr}='#{key}']")&.[]("content") }
    assert_equal "Join / Manage HostPilot's crew: Desert Convoy Run", meta.("property", "og:title")
    desc = meta.("property", "og:description")
    assert_includes desc, "Desert Convoy Run"
    assert_includes desc, @event.start_date.utc.strftime("%H:%M UTC")
    assert_includes desc, "Captain HostPilot"
    assert_includes desc, %(Starfarer Gemini "Desert Rose")
    assert_includes desc, "1 of 6 stations crewed"
    assert_includes desc, "Open: Pilot, Co Pilot, Payload Specialist, Technician, Passenger"
    assert_equal @event.start_date.iso8601, meta.("property", "event:start_time")
    assert_equal "5 open · Starfarer Gemini \"Desert Rose\" (ALT-#{@host_ship.ship_fid})", meta.("name", "twitter:data2")
    assert_match %r{/assets/crew_lobby.*\.png\z}, meta.("property", "og:image")
    assert_match %r{/join_crew/HostPilot\z}, meta.("property", "og:url")
  end

  test "a captain found by Discord username still gets share tags" do
    @host.update_columns(rsi_username: nil)
    get join_crew_path(@host.username)
    assert_includes page.at_css("meta[property='og:title']")["content"], "Join / Manage"
    assert_match %r{/join_crew/#{@host.username}\z}, page.at_css("meta[property='og:url']")["content"]
  end

  test "a captain with no upcoming ships still unfurls" do
    @event.update_columns(start_date: 2.days.ago)
    get join_crew_path("HostPilot")
    assert_equal "Join / Manage HostPilot's crew", page.at_css("meta[property='og:title']")["content"]
    assert_includes page.at_css("meta[property='og:description']")["content"], "isn't flying a ship on an upcoming event"
  end

  test "shows the captain's ships as a Win95 window with stations and a board form" do
    EventShipCrew.create!(user: make_user("crew", rsi_username: "CrewPilot"), event_ship: @host_ship, role: "Engineer")
    login_as(@guest)

    get join_crew_path("hostpilot")
    assert_response :success
    assert page.at_css("#invite-page.invite-page--crew .w95-window[data-event-invite-target=window]")
    assert_equal "crew_window_offset", page.at_css("#invite-page")["data-event-invite-drag-key-value"]
    assert_includes page.at_css(".w95-titlebar").text, "HostPilot's fleet"
    assert_equal desktop_path, page.at_css(".w95-titlebar a.w95-close")["href"]
    assert_includes page.at_css("fieldset.crew-event legend").text, "Desert Convoy Run"
    ship = page.at_css("#crew-ship-#{@host_ship.id}")
    assert_includes ship.text, "CrewPilot"
    assert_includes ship.text, "Starfarer Gemini"
    roles = ship.css("select[name='event_ship_crew[role]'] option").map { |o| o["value"] }
    assert_equal EventShipCrew::ROLES - ["Engineer"], roles, "taken stations aren't offered"
    assert_equal "GuestPilot", ship.at_css("input[name='event_ship_crew[rsi_username]']")["value"]
  end

  test "boarding a ship checks the RSI handle and returns to the page" do
    login_as(@guest)
    get join_crew_path("HostPilot")
    params = { event_ship_crew: { event_ship_id: @host_ship.id, role: "Pilot", rsi_username: "GuestPilot" } }

    Codex::RsiHandle.stub(:exists?, false) do
      post event_ship_crews_path, params: params, headers: { "HTTP_REFERER" => join_crew_url("HostPilot") }
    end
    assert_redirected_to join_crew_url("HostPilot")
    assert_match(/wasn't found on the RSI site/, flash[:alert])
    assert_equal 0, @host_ship.event_ship_crews.count

    Codex::RsiHandle.stub(:exists?, true) do
      post event_ship_crews_path, params: params, headers: { "HTTP_REFERER" => join_crew_url("HostPilot") }
    end
    assert_redirected_to join_crew_url("HostPilot")
    follow_redirect!
    ship = page.at_css("#crew-ship-#{@host_ship.id}")
    assert_includes ship.at_css(".crew-ship-foot").text, "You're aboard as Pilot"
    assert ship.at_css(".crew-ship-foot form input[value=delete]"), "a Leave ship button"
  end

  test "a taken station can't be boarded twice" do
    EventShipCrew.create!(user: make_user("crew", rsi_username: "CrewPilot"), event_ship: @host_ship, role: "Pilot")
    login_as(@guest)
    Codex::RsiHandle.stub(:exists?, true) do
      post event_ship_crews_path, params: { event_ship_crew: { event_ship_id: @host_ship.id, role: "Pilot", rsi_username: "GuestPilot" } },
                                  headers: { "HTTP_REFERER" => join_crew_url("HostPilot") }
    end
    assert_match(/already taken/, flash[:alert])
    assert_equal 1, @host_ship.event_ship_crews.count
  end

  test "the host sees remove buttons and no board form" do
    EventShipCrew.create!(user: make_user("crew", rsi_username: "CrewPilot"), event_ship: @host_ship, role: "Engineer")
    login_as(@host)
    get join_crew_path("HostPilot")
    ship = page.at_css("#crew-ship-#{@host_ship.id}")
    assert_includes ship.text, "Remove"
    assert_nil ship.at_css("select[name='event_ship_crew[role]']")
    assert_includes page.at_css(".invite-kicker").text, "Your crew page"
  end

  test "people already flying in the event aren't offered a station" do
    join(@guest, ship_name: "Night Hauler")
    login_as(@guest)
    get join_crew_path("HostPilot")
    ship = page.at_css("#crew-ship-#{@host_ship.id}")
    assert_includes ship.text, "Retire as captain to crew here instead"
    assert_nil ship.at_css("select")
  end

  test "past events are left out and an empty captain gets a friendly note" do
    @event.update_columns(start_date: 3.days.ago)
    login_as(@guest)
    get join_crew_path("HostPilot")
    assert_response :success
    assert_includes page.at_css(".invite-empty").text, "isn't flying a ship on any upcoming event"
  end

  test "an unknown captain shows a not-found window instead of an error" do
    login_as(@guest)
    get join_crew_path("NobodyHere")
    assert_response :not_found
    assert_includes page.at_css(".w95-titlebar").text, "Join Crew"
    assert_includes page.text, "NobodyHere"
  end
end
