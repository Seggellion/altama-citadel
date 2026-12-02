module Codex
  # Converts between real-world years and Star Citizen (SC) years for the Codex.
  # SC year = real year + OFFSET (real 2026 = SC 2956). Year boundaries follow ZONE.
  module Calendar
    OFFSET = 930
    # The org's zone (Pacific, as in the Extra Life code). Used when the viewer's browser zone is
    # unknown: link previews, first visits, and the default SC year boundary.
    ZONE = "America/Vancouver".freeze

    module_function

    # SC year of a real-world time. The year boundary follows zone (default: the org zone);
    # views pass the viewer's zone so the year agrees with the date they are shown.
    def sc_year(time, zone = ZONE)
      time.in_time_zone(zone).year + OFFSET
    end

    # The present SC year. ENV["CODEX_NOW_YEAR"] (an SC year, e.g. "2956") overrides it.
    def current_sc_year(zone = ZONE)
      override = ENV["CODEX_NOW_YEAR"].to_s.strip
      return Integer(override, 10) if override.match?(/\A-?\d+\z/)

      sc_year(Time.current, zone)
    end

    # Real-world year for an SC year.
    def real_year(sc_year)
      sc_year - OFFSET
    end
  end
end
