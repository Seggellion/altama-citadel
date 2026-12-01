module Codex
  # Converts between real-world years and Star Citizen (SC) years for the Codex.
  # SC year = real year + OFFSET (real 2026 = SC 2956). Year boundaries follow ZONE.
  module Calendar
    OFFSET = 930
    ZONE = "America/Toronto".freeze

    module_function

    # SC year of a real-world time, using the Codex time zone for the year boundary.
    def sc_year(time)
      time.in_time_zone(ZONE).year + OFFSET
    end

    # The present SC year. ENV["CODEX_NOW_YEAR"] (an SC year, e.g. "2956") overrides it.
    def current_sc_year
      override = ENV["CODEX_NOW_YEAR"].to_s.strip
      return Integer(override, 10) if override.match?(/\A-?\d+\z/)

      sc_year(Time.current)
    end

    # Real-world year for an SC year.
    def real_year(sc_year)
      sc_year - OFFSET
    end
  end
end
