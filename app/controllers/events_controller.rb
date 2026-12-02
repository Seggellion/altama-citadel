class EventsController < ApplicationController
  # Signed-in users may list and view events. Creating needs an administrator; editing,
  # opening/closing and deleting need an administrator or the event's owner (EventPermissions).
  # The old check (authorize_manager!) was inverted: it turned administrators away and let every
  # other signed-in user, guests included, create, change and delete any event.
  before_action :require_login
  before_action :set_event, only: %i[ show edit update destroy open_event ]
  before_action :task_manager
  before_action :require_event_creator!, only: %i[ new create ]
  before_action :require_event_manager!, only: %i[ edit update destroy open_event ]

  # GET /events or /events.json
  def index
    @events = Event.all
  end

  # GET /events/1 or /events/1.json
  def show
  end

  # GET /events/new
  def new
    @event = Event.new
  end

  # GET /events/1/edit
  def edit
  end

  # POST /events or /events.json
  def create
    @event = Event.new(event_params)
    @event.owner_id = current_user.id
    @event.staff_code = (0...5).map { ('a'..'z').to_a[rand(26)] }.join
    @current_task = @all_tasks.find_by(name: "Conquest" )

    respond_to do |format|
      if @event.save
        unless @current_task.nil?
        format.html { redirect_to conquest_event_path(id: @event), notice: "Event was successfully created." }
        else
          format.html { redirect_to root_path, notice: "Event created." }
        end
        format.json { render :show, status: :created, location: @event }

      else
        format.html { render :new, status: :unprocessable_entity }
        format.json { render json: @event.errors, status: :unprocessable_entity }
      end
    end
  end

  # PATCH /open_event?event_id=1: toggles sign-ups open/closed.
  def open_event
    @event.toggle_open

    respond_to do |format|
      format.html { redirect_to root_path, notice: "Event updated." }
      format.json { render :show, status: :ok, location: @event }
    end
  end

  # PATCH/PUT /events/1 or /events/1.json
  def update
    respond_to do |format|
      if @event.update(event_params)
        format.html { redirect_to root_path, notice: "Event updated." }
        format.json { render :show, status: :ok, location: @event }
      else
        format.html { render :edit, status: :unprocessable_entity }
        format.json { render json: @event.errors, status: :unprocessable_entity }
      end
    end
  end

  # DELETE /events/1 or /events/1.json
  def destroy
    @event.destroy
    respond_to do |format|
      format.html { redirect_to root_path, notice: "Event was successfully destroyed." }
      format.json { head :no_content }
    end
  end

  private
    # Use callbacks to share common setup or constraints between actions.
    def set_event
      @event = Event.find(params[:id] || params[:event_id])
    end

    def require_event_creator!
      deny_event_access! unless can_create_events?
    end

    def require_event_manager!
      deny_event_access! unless can_manage_event?(@event)
    end

    # Only allow a list of trusted parameters through. owner_id is not accepted from the form:
    # the creator becomes the owner, and ownership can't be reassigned through this endpoint.
    # start_date is typed in the viewer's time zone (datetime-local has no zone) and stored as UTC.
    def event_params
      attrs = params.require(:event).permit(:title, :start_date, :capture_limit, :tournament_id,
       :description, :event_type, :keyword_required, :maximum_attendees, :open)
      attrs[:start_date] = Codex::EventTime.parse(attrs[:start_date], viewer_time_zone) if attrs.key?(:start_date)
      attrs
    end
end
