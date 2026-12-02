# Helpers for the Codex timeline's event pull-out panel (app/views/codex_events/*).
module CodexEventsHelper
  # Administrators and the event's owner may edit, open/close and delete it (EventPermissions).
  def codex_event_manager?(event)
    can_manage_event?(event)
  end

  # "Jan 10, 2956 · 8:00 PM EST": the SC date and time in the viewer's zone (plain text).
  def codex_sc_datetime(time)
    Codex::EventTime.sc_label(time, viewer_time_zone)
  end

  # "Sat, Jan 10, 2026 · 8:00 PM EST · 01:00 UTC": real-world time in the viewer's zone (plain text).
  def codex_real_datetime(time)
    return "" unless time

    "#{Codex::EventTime.label(time, viewer_time_zone)} · #{Codex::EventTime.utc_clock(time)}"
  end

  # <time datetime="…Z" data-local="…">, rendered in the viewer's zone and re-formatted in the
  # browser's zone by local_time.js. style: "datetime", "sc-datetime", "date" or "time".
  def codex_time_tag(time, style: "datetime", zone: viewer_time_zone)
    return content_tag(:span, "Undated") unless time

    text = case style
           when "sc-datetime" then Codex::EventTime.sc_label(time, zone)
           when "date" then time.in_time_zone(zone).strftime("%b %-d")
           when "time" then Codex::EventTime.clock(time.in_time_zone(zone))
           else Codex::EventTime.label(time, zone)
           end
    data = { local: style }
    data[:sc_offset] = Codex::Calendar::OFFSET if style == "sc-datetime"
    content_tag(:time, text, datetime: time.utc.iso8601, data: data)
  end

  # Value for a datetime-local input: the wall-clock time in zone.
  def codex_datetime_value(time, zone = viewer_time_zone)
    Codex::EventTime.input_value(time, zone)
  end

  # "Toronto (EST, UTC−05:00)"
  def codex_zone_label(zone = viewer_time_zone, at: Time.current)
    Codex::EventTime.zone_label(zone, at)
  end

  # Everyone going: captains plus their crews.
  def codex_attendee_count(event)
    event.event_users.size + event.event_ships.sum { |ship| ship.event_ship_crews.size }
  end

  # The event's limit (events.maximum_attendees) is on captains, i.e. ships. "3 / 15 ships".
  def codex_captain_label(event)
    count = event.event_users.size
    limit = event.maximum_attendees.to_i
    limit.positive? ? "#{count} / #{limit} ships#{' (full)' if count >= limit}" : "#{count} ships, no limit"
  end

  # Wraps a field with the error outline and message, if the form has an error on it.
  def codex_field(form_object, attribute, label:, for_id:, hint: nil, &block)
    error = form_object.errors.full_messages_for(attribute).first
    content_tag(:div, class: ["enc-field", ("has-error" if error)].compact.join(" ")) do
      safe_join([
        label_tag(for_id, label, class: "enc-field__label"),
        content_tag(:div, class: "enc-field__control") do
          safe_join([capture(&block),
                     (content_tag(:span, error, class: "enc-field__error", role: "alert") if error),
                     (content_tag(:span, hint, class: "enc-field__hint") if hint)].compact)
        end
      ])
    end
  end
end
