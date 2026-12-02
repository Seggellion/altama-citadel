# The Codex timeline's event pull-out panel. Every action renders a fragment wrapped in the
# "codex_event_panel" Turbo Frame: event details (show), the New event / series wizard (new,
# create), the edit tabs (edit, update) and the series editor (edit_series, update_series).
# Successful saves render codex_events/saved, which tells the page to reload and focus the event.
class CodexEventsController < ApplicationController
  layout false

  before_action :require_panel_login
  before_action :set_event, only: %i[show edit update destroy]
  before_action :require_admin!, only: %i[new create]
  before_action :require_event_manager!, only: %i[edit update destroy]
  before_action :set_series, only: %i[edit_series update_series]

  def show
    @myfleetships = current_user.userships.where(show_information: true)
  end

  def new
    @form = Codex::EventForm.new(kind: params[:kind].presence_in(Codex::EventForm::KINDS) || "event",
                                 time_zone: viewer_time_zone)
  end

  def create
    @form = Codex::EventForm.new(form_params.to_h.reverse_merge("time_zone" => viewer_time_zone.tzinfo.name))
    if (event = @form.create(owner: current_user))
      render :saved, locals: { event: event, message: @form.series? ? "Series created." : "Event created." }
    else
      render :new, status: :unprocessable_entity
    end
  end

  def edit
    @form = Codex::EventForm.from_event(@event, time_zone: viewer_time_zone)
  end

  def update
    @form = Codex::EventForm.from_event(@event, time_zone: viewer_time_zone)
    @form.assign_attributes(form_params.except(:kind, :series_rows, :must_join_all))
    if @form.update(@event)
      render :saved, locals: { event: @event, message: "Event saved." }
    else
      render :edit, status: :unprocessable_entity
    end
  end

  def destroy
    @event.destroy
    render :saved, locals: { event: nil, message: "Event deleted." }
  end

  def edit_series
    @series_events = @series.events.order(:start_date, :id)
  end

  def update_series
    attrs = params.require(:event_series).permit(:title, :must_join_all)
    @series.assign_attributes(title: attrs[:title].to_s.strip, must_join_all: attrs[:must_join_all] == "1")
    @series_events = @series.events.order(:start_date, :id)
    if @series.title.blank?
      @series.errors.add(:title, "can't be blank")
      render :edit_series, status: :unprocessable_entity
    else
      @series.save!
      render :saved, locals: { event: @series_events.first, message: "Series saved." }
    end
  end

  private

  def form_params
    params.require(:codex_event).permit(
      :kind, :title, :event_type, :description, :start_date, :time_zone, :open, :maximum_attendees,
      :keyword_required, :capture_limit, :tournament_id, :must_join_all,
      series_rows: %i[start_date title]
    )
  end

  def set_event
    @event = Event.includes(*Codex::Timeline::ORG_EVENT_PRELOADS).find(params[:id])
  end

  def set_series
    @series = EventSeries.find(params[:id])
    deny! unless can_manage_series?(@series)
  end

  def require_panel_login
    return if current_user

    render :denied, locals: { message: "Please sign in to see events." }, status: :unauthorized
  end

  def require_admin!
    deny! unless can_create_events?
  end

  def require_event_manager!
    deny! unless can_manage_event?(@event)
  end

  def deny!
    render :denied, locals: { message: "Only an administrator or the event's owner can do that." }, status: :forbidden
  end
end
