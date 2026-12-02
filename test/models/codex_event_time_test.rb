require "test_helper"

# Codex::EventTime: reading typed wall-clock times in a zone, and labelling instants.
class CodexEventTimeTest < ActiveSupport::TestCase
  self.fixture_table_names = []

  def zone(name) = Codex::EventTime.zone_for(name)

  test "a typed time is read in the viewer's zone and stored as the right UTC instant" do
    {
      ["America/Toronto", "2027-01-10T20:00"] => Time.utc(2027, 1, 11, 1),      # EST, UTC-5
      ["America/Toronto", "2027-07-10T20:00"] => Time.utc(2027, 7, 11, 0),      # EDT, UTC-4
      ["America/Los_Angeles", "2027-01-10T20:00"] => Time.utc(2027, 1, 11, 4),  # PST, UTC-8
      ["America/Vancouver", "2027-01-10T20:00"] => Time.utc(2027, 1, 11, 3),    # BC: UTC-7 all year
      ["Europe/London", "2027-01-10T20:00"] => Time.utc(2027, 1, 10, 20),       # GMT
      ["Europe/London", "2027-07-10T20:00"] => Time.utc(2027, 7, 10, 19)        # BST, UTC+1
    }.each do |(name, typed), expected|
      assert_equal expected, Codex::EventTime.parse(typed, zone(name)).utc, "#{typed} in #{name}"
    end
  end

  test "daylight saving: the offset is the one on the event's date, not today's" do
    toronto = zone("America/Toronto")
    # Toronto switched to EDT at 2:00 on Mar 14, 2027.
    assert_equal Time.utc(2027, 3, 14, 6, 30), Codex::EventTime.parse("2027-03-14T01:30", toronto).utc
    assert_equal Time.utc(2027, 3, 14, 7, 30), Codex::EventTime.parse("2027-03-14T03:30", toronto).utc
    # 2:30 doesn't exist that night; it is moved forward rather than failing.
    gap = Codex::EventTime.parse("2027-03-14T02:30", toronto)
    assert gap
    assert_equal "EDT", gap.strftime("%Z")
  end

  test "round trip: the input value is the wall-clock time that was typed" do
    %w[America/Toronto America/Vancouver Europe/London Asia/Kolkata].each do |name|
      stored = Codex::EventTime.parse("2027-11-07T19:45", zone(name))
      assert_equal "2027-11-07T19:45", Codex::EventTime.input_value(stored, zone(name)), name
    end
  end

  test "labels carry the zone abbreviation for that date" do
    instant = Time.utc(2027, 1, 11, 1) # 8 PM in Toronto
    assert_equal "Sun, Jan 10, 2027 · 8:00 PM EST", Codex::EventTime.label(instant, zone("America/Toronto"))
    assert_equal "Sun, Jan 10, 2027 · 5:00 PM PST", Codex::EventTime.label(instant, zone("America/Los_Angeles"))
    assert_equal "Mon, Jan 11, 2027 · 1:00 AM GMT", Codex::EventTime.label(instant, zone("Europe/London"))
    assert_equal "Jan 10, 2957 · 8:00 PM EST", Codex::EventTime.sc_label(instant, zone("America/Toronto"))
    assert_equal "Sat, Jul 10, 2027 · 8:00 PM BST", Codex::EventTime.label(Time.utc(2027, 7, 10, 19), zone("Europe/London"))
    assert_equal "01:00 UTC", Codex::EventTime.utc_clock(instant)
    assert_match(/UTC\+05:30\z/, Codex::EventTime.label(instant, zone("Asia/Kolkata"))) unless Codex::EventTime.label(instant, zone("Asia/Kolkata")).end_with?("IST")
  end

  test "public label (unknown audience) uses the org zone plus UTC" do
    assert_equal "America/Vancouver", Codex::EventTime.org_zone.tzinfo.name
    assert_equal "Sun, Jan 10, 2027 · 6:00 PM MST (01:00 UTC)", Codex::EventTime.public_label(Time.utc(2027, 1, 11, 1))
  end

  test "zone label" do
    assert_equal "Toronto (EST, UTC−05:00)", Codex::EventTime.zone_label(zone("America/Toronto"), Time.utc(2027, 1, 1))
    assert_equal "Los Angeles (PDT, UTC−07:00)", Codex::EventTime.zone_label(zone("America/Los_Angeles"), Time.utc(2027, 7, 1))
  end

  test "only real IANA zones are accepted" do
    assert zone("Europe/London")
    assert_nil zone("Mars/Olympus_Mons")
    assert_nil zone("../../etc/passwd")
    assert_nil zone("")
    assert_nil zone("A" * 100)
  end

  test "SC year follows the zone it is viewed in" do
    instant = Time.utc(2027, 1, 1, 5) # Dec 31, 9 PM in Vancouver; Jan 1, 5 AM in London
    assert_equal 2956, Codex::Calendar.sc_year(instant, "America/Vancouver")
    assert_equal 2957, Codex::Calendar.sc_year(instant, "Europe/London")
  end
end
