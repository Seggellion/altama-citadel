module Codex
  # Event times: parsing what people type (wall-clock time in their own time zone) into UTC
  # instants, and formatting instants back for a given zone with an explicit abbreviation.
  #
  # Event#start_date is stored as a UTC instant. Forms send datetime-local values ("2026-01-10T20:00",
  # no zone); they are read in the viewer's zone, so 20:00 typed in Toronto in January is stored
  # as 01:00 UTC the next day. Offsets are computed for the event's own date, so daylight saving
  # is handled (a July 20:00 in Toronto is EDT, UTC-4).
  module EventTime
    module_function

    # The org's zone (Pacific, America/Vancouver), used when the viewer's zone is unknown (share
    # previews, first visits). The browser's zone always wins when it is known.
    def org_zone
      ActiveSupport::TimeZone[Calendar::ZONE]
    end

    # A valid ActiveSupport::TimeZone for an IANA name ("Europe/London"), or nil.
    def zone_for(name)
      return name if name.is_a?(ActiveSupport::TimeZone)

      name = name.to_s.strip
      return nil if name.empty? || name.length > 64 || name !~ %r{\A[A-Za-z0-9_+\-/]+\z}

      zone = ActiveSupport::TimeZone[name]
      zone&.tzinfo ? zone : nil
    rescue TZInfo::InvalidTimezoneIdentifier, ArgumentError
      nil
    end

    # "2026-01-10T20:00" read as a wall-clock time in zone -> TimeWithZone (UTC instant), or nil.
    def parse(value, zone)
      return value.in_time_zone(zone) if value.is_a?(Time) || value.is_a?(ActiveSupport::TimeWithZone)
      return nil if value.blank?

      zone.parse(value.to_s)
    rescue ArgumentError
      nil
    end

    # Value for a datetime-local input, in zone.
    def input_value(time, zone)
      time&.in_time_zone(zone)&.strftime("%Y-%m-%dT%H:%M")
    end

    # "Sat, Jan 10, 2026 · 8:00 PM EST"
    def label(time, zone, year: true, weekday: true)
      return "" unless time

      local = time.in_time_zone(zone)
      day = local.strftime(weekday ? "%a, %b %-d" : "%b %-d")
      day += ", #{local.year}" if year
      "#{day} · #{clock(local)}"
    end

    # "Jan 10, 2956 · 8:00 PM EST": the SC date and time (real year + Calendar::OFFSET).
    def sc_label(time, zone)
      return "Undated" unless time

      local = time.in_time_zone(zone)
      "#{local.strftime('%b %-d')}, #{local.year + Calendar::OFFSET} · #{clock(local)}"
    end

    # "8:00 PM EST"
    def clock(local)
      "#{local.strftime('%-l:%M %p')} #{abbreviation(local)}"
    end

    # "EST", "EDT", "BST"... or "UTC+05:30" when the zone has no letter abbreviation.
    def abbreviation(local)
      abbr = local.strftime("%Z")
      abbr.match?(/\A[A-Z]{2,5}\z/) ? abbr : "UTC#{offset(local)}"
    end

    # "−05:00" (Unicode minus)
    def offset(local)
      local.formatted_offset.sub("-", "−")
    end

    # "01:00 UTC"
    def utc_clock(time)
      time ? "#{time.utc.strftime('%H:%M')} UTC" : ""
    end

    # For audiences whose zone we don't know (link previews, Discord): org zone plus UTC.
    # "Sat, Jan 10, 2026 · 8:00 PM EST (01:00 UTC)"
    def public_label(time)
      time ? "#{label(time, org_zone)} (#{utc_clock(time)})" : ""
    end

    # "Toronto (EST, UTC−05:00)" for the zone on the given date.
    def zone_label(zone, at = Time.current)
      local = at.in_time_zone(zone)
      "#{city(zone)} (#{abbreviation(local)}, UTC#{offset(local)})"
    end

    # "America/Los_Angeles" -> "Los Angeles"
    def city(zone)
      zone.tzinfo.name.split("/").last.tr("_", " ")
    end
  end
end
