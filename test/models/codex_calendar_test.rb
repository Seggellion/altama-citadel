require "test_helper"

class CodexCalendarTest < ActiveSupport::TestCase
  self.fixture_table_names = []

  setup { @saved_override = ENV.delete("CODEX_NOW_YEAR") }
  teardown { @saved_override ? ENV["CODEX_NOW_YEAR"] = @saved_override : ENV.delete("CODEX_NOW_YEAR") }

  test "SC year is the real year plus 930" do
    assert_equal 930, Codex::Calendar::OFFSET
    assert_equal 2956, Codex::Calendar.sc_year(Time.utc(2026, 6, 1))
    assert_equal 2026, Codex::Calendar.real_year(2956)
  end

  test "the default year boundary follows Pacific time, not UTC" do
    # 07:00 UTC on Jan 1 2027 is still Dec 31 in Vancouver (UTC-7); 08:00 UTC is 1 AM Jan 1.
    assert_equal 2956, Codex::Calendar.sc_year(Time.utc(2027, 1, 1, 6, 59))
    assert_equal 2957, Codex::Calendar.sc_year(Time.utc(2027, 1, 1, 8, 0))
    # An explicit zone still works: 03:00 UTC is Dec 31 in Toronto, 06:00 UTC is Jan 1.
    assert_equal 2956, Codex::Calendar.sc_year(Time.utc(2027, 1, 1, 3, 0), "America/Toronto")
    assert_equal 2957, Codex::Calendar.sc_year(Time.utc(2027, 1, 1, 6, 0), "America/Toronto")
  end

  test "current SC year follows the clock" do
    travel_to Time.utc(2026, 12, 1, 12) do
      assert_equal 2956, Codex::Calendar.current_sc_year
    end
  end

  test "CODEX_NOW_YEAR overrides the current SC year" do
    ENV["CODEX_NOW_YEAR"] = "2960"
    assert_equal 2960, Codex::Calendar.current_sc_year
  end

  test "a blank or non-numeric override is ignored" do
    travel_to Time.utc(2026, 12, 1, 12) do
      ENV["CODEX_NOW_YEAR"] = " "
      assert_equal 2956, Codex::Calendar.current_sc_year
      ENV["CODEX_NOW_YEAR"] = "soon"
      assert_equal 2956, Codex::Calendar.current_sc_year
    end
  end
end
