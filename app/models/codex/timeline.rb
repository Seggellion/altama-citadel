module Codex
  # Everything the Encarta-style timeline view needs, loaded with one query per collection.
  # All years are SC years; offsets are fractional years from start_year (used as CSS --y).
  class Timeline
    ROUND_TO = 25        # the canvas starts on a multiple of this
    FUTURE_MARGIN = 10   # years of empty canvas after the present / last item
    MARK_EVERY = 5       # watermark candidates; the view shows every 5/10/25/50/100 by zoom

    # Attendee data the org event items and their join/leave popups read, preloaded once.
    ORG_EVENT_PRELOADS = [{ event_users: :user }, { event_ships: [:usership, { event_ship_crews: :user }] }].freeze

    attr_reader :entries, :eras, :org_events, :undated_events, :present_year, :start_year, :end_year, :zone

    # False until the timeline migrations have run on this database (e.g. code deployed before
    # db:migrate). Asks the database directly rather than the schema cache, so it turns true as
    # soon as the migrations finish, without a restart.
    def self.available?
      connection = ActiveRecord::Base.connection
      connection.data_source_exists?("timeline_eras") &&
        connection.data_source_exists?("timeline_entries") &&
        connection.column_exists?(:timeline_eras, :icon_path)
    end

    # zone: the viewer's time zone. Org event dates, times and SC years are worked out in it, so an
    # event's label and the year column it sits in always agree for that viewer (a Dec 31, 9 PM
    # Pacific event is in the old year for a Vancouver viewer and the new year for a London one).
    def initialize(zone: EventTime.org_zone)
      @zone = zone
      @present_year = Calendar.current_sc_year(zone)
      @entries = TimelineEntry.visible.with_attached_icon.includes(:timeline_era, :article).to_a
      @org_events = Event.timeline_dated.includes(*ORG_EVENT_PRELOADS).order(:start_date, :id).to_a
      # Events without a date are still shown, at the present line, so none silently disappear.
      @undated_events = Event.where(start_date: nil).includes(*ORG_EVENT_PRELOADS).order(:id).to_a

      first = [entries.map(&:year).min, TimelineEra.minimum(:start_year),
               org_events.map { |e| org_event_year(e) }.min, present_year].compact.min
      @start_year = (first / ROUND_TO) * ROUND_TO
      @eras = TimelineEra.overlapping(@start_year, nil).to_a

      last = [entries.map(&:year).max, eras.filter_map(&:end_year).max,
              org_events.map { |e| org_event_year(e) }.max, present_year].compact.max
      @end_year = last + FUTURE_MARGIN
    end

    def span
      end_year - start_year
    end

    def offset(year, month = nil, day = nil)
      fraction = month ? ((month - 1) + ((day || 1) - 1) / 31.0) / 12.0 : 0
      (year - start_year + fraction).round(4)
    end

    def entry_offset(entry)
      offset(entry.year, entry.month, entry.day)
    end

    # Lanes in display order; each lane is one horizontal stripe of eras.
    def lanes
      eras.map(&:lane).uniq.sort
    end

    def eras_in_lane(lane)
      eras.select { |era| era.lane == lane }
    end

    def era_offset(era)
      offset([era.start_year, start_year].max)
    end

    def era_length(era)
      ([era.end_year || end_year, end_year].min - [era.start_year, start_year].max).clamp(0, span)
    end

    def mark_years
      first = (start_year / MARK_EVERY.to_f).ceil * MARK_EVERY
      (first..end_year).step(MARK_EVERY)
    end

    # CSS classes saying which zoom intervals (5/10/25/50/100 years) a watermark year belongs to.
    def mark_classes(year)
      [5, 10, 25, 50, 100].select { |n| (year % n).zero? }.map { |n| "m#{n}" }.join(" ")
    end

    # Every org event shown on the timeline: dated ones in date order, then undated ones.
    def all_org_events
      org_events + undated_events
    end

    def org_event_year(event)
      event.start_date ? Calendar.sc_year(event.start_date, zone) : present_year
    end

    def org_event_offset(event)
      return offset(present_year) unless event.start_date

      local = event.start_date.in_time_zone(zone)
      offset(org_event_year(event), local.month, local.day)
    end

    def org_event_date_label(event)
      return "Undated" unless event.start_date

      EventTime.sc_label(event.start_date, zone)
    end

    # Names of everyone on the event: captains who joined, then their crews (preloaded, no queries).
    def org_event_attendees(event)
      captains = event.event_users.map(&:user)
      crew = event.event_ships.flat_map { |ship| ship.event_ship_crews.map(&:user) }
      (captains + crew).compact.uniq.map { |user| user.rsi_username.presence || user.username }
    end

    # "12 attended · 4 ships" for past events, "3 signed up · 2/15 ships" for upcoming ones.
    # The event limit (maximum_attendees) counts captains, i.e. ships; crew are unlimited.
    def org_event_attendance_label(event)
      count = org_event_attendees(event).size
      verb = event.started? ? "attended" : "signed up"
      ships = event.event_users.size
      limit = event.maximum_attendees.to_i
      ship_text = limit.positive? ? "#{ships}/#{limit} ships" : "#{ships} #{'ship'.pluralize(ships)}"
      "#{count} #{verb} · #{ship_text}"
    end
  end
end
