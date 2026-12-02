# Helpers for the Codex timeline's event pull-out panel (app/views/codex_events/*).
module CodexEventsHelper
  # Administrators and the event's owner may edit, open/close and delete it.
  def codex_event_manager?(event)
    return false unless current_user && event

    current_user.isAdmin? || event.owner_id == current_user.id
  end

  # "Jan 10, 2956 · 20:00": the SC date of a stored time (stored and entered as UTC wall time).
  def codex_sc_datetime(time)
    return "Undated" unless time

    "#{time.strftime('%b')} #{time.day}, #{time.year + Codex::Calendar::OFFSET} · #{time.strftime('%H:%M')}"
  end

  # "Jan 10, 2026 20:00 UTC": the real-world date, shown small next to the SC date.
  def codex_real_datetime(time)
    time ? time.strftime("%b %-d, %Y %H:%M UTC") : ""
  end

  # Value for a datetime-local input.
  def codex_datetime_value(time)
    time&.strftime("%Y-%m-%dT%H:%M")
  end

  def codex_attendee_count(event)
    event.event_users.size + event.event_ships.sum { |ship| ship.event_ship_crews.size }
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
