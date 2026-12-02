# Who may manage org events (Event / EventSeries), shared by every controller that changes them
# (EventsController, EventSeriesController, ConquestController, CodexEventsController) and by
# their views.
#
#   - Creating events or series: administrators (User#isAdmin?, user_type 0).
#   - Editing, opening/closing or deleting an event: administrators and the event's owner.
#   - Editing or deleting a series: administrators and the owner of any event in it.
#
# Members join and leave events through EventUsersController, not through these checks.
module EventPermissions
  extend ActiveSupport::Concern

  included do
    helper_method :can_create_events?, :can_manage_event?, :can_manage_series? if respond_to?(:helper_method)
  end

  def can_create_events?
    current_user.present? && current_user.isAdmin?
  end

  def can_manage_event?(event)
    return false unless current_user && event

    current_user.isAdmin? || (event.owner_id.present? && event.owner_id == current_user.id)
  end

  def can_manage_series?(series)
    return false unless current_user && series
    return true if current_user.isAdmin?

    Event.where(event_series_id: series.id, owner_id: current_user.id).exists?
  end

  private

  # Rejects a request that lacks event permissions in the shape the caller expects:
  # 403 for JSON / Turbo Stream, otherwise a redirect home with an alert.
  def deny_event_access!(message = "You are not authorized to perform this action.")
    respond_to do |format|
      format.json { render json: { error: message }, status: :forbidden }
      format.turbo_stream { head :forbidden }
      format.any { redirect_to root_path, alert: message }
    end
  end
end
