class EventShipCrewsController < ApplicationController
  # Include the verification logic (or move it to a Concern if used in multiple controllers)
  
  def create
  back = request.referer || root_path
  return redirect_to(back, alert: "Sign in with Discord first.") unless current_user
  @event_ship = EventShip.find_by(id: event_ship_crew_params[:event_ship_id])
  return redirect_to(back, alert: "Pick a ship to join.") unless @event_ship
  return redirect_to(back, alert: "This event has already started.") if @event_ship.event&.started?
  rsi_username = event_ship_crew_params[:rsi_username].to_s.strip

  # 1. Backend Verification of RSI Handle (a handle already on the account was checked before)
  unless rsi_username.present? && (rsi_username == current_user.rsi_username || verify_rsi_username_exists(rsi_username))
    respond_to do |format|
      format.turbo_stream do
        render turbo_stream: turbo_stream.update(
          "crew_form_error_#{@event_ship.id}", 
          html: "<div class='alert alert-danger small p-1 mb-2'>RSI Handle '#{rsi_username}' not found.</div>".html_safe
        )
      end
      format.html { redirect_to back, alert: "RSI handle '#{rsi_username}' wasn't found on the RSI site." }
    end
    return
  end

  # 2. Update User logic
  if current_user.rsi_username != rsi_username
    begin
      current_user.update!(rsi_username: rsi_username)
    rescue ActiveRecord::RecordInvalid, ActiveRecord::RecordNotUnique
      return redirect_to(back, alert: "The RSI handle '#{rsi_username}' is already linked to another account.")
    end
  end

  # 3. Create the Crew Record
  @crew_member = @event_ship.event_ship_crews.new(
    user: current_user, 
    role: event_ship_crew_params[:role]
  )

  if @crew_member.save
    # -------------------------------------------------------------
    # CHANGED: Redirect back to the page they came from (Referer)
    # This acts as a page refresh, showing the "Aboard" state.
    # -------------------------------------------------------------
    redirect_to back, notice: "Welcome aboard!"
  else
    respond_to do |format|
      format.turbo_stream do
        render turbo_stream: turbo_stream.update(
          "crew_form_error_#{@event_ship.id}", 
          html: "<div class='alert alert-warning small p-1 mb-2'>#{@crew_member.errors.full_messages.join(', ')}</div>".html_safe
        )
      end
      format.html { redirect_to back, alert: "Could not join the crew: #{@crew_member.errors.full_messages.to_sentence}." }
    end
  end
end

  # Your existing verification logic
  def verify_username
    rsi_username = params[:rsi_username]
    
    @username_exists = verify_rsi_username_exists(rsi_username)
  
    respond_to do |format|
      format.turbo_stream do
        # We render a partial that likely contains a checkmark or red X
        render turbo_stream: turbo_stream.update("username_verification_result", partial: "codex/verify_username", locals: { valid: @username_exists })
      end
    end
  end

  def destroy
    @crew_member = EventShipCrew.find(params[:id])
    
    # Determine the host (owner) of the ship this crew member is on
    @host = @crew_member.event_ship.usership.user

    # Security Check: Only the Host (or the user themselves) can remove a crew member
    # Logic: "If I am the host OR I am the crew member trying to leave"
    if current_user == @host || current_user == @crew_member.user
      
      @crew_member.destroy
      
      # Determine message based on who performed the action
      msg = (current_user == @host) ? "Crew member removed." : "You have left the ship."
      
      redirect_to request.referer || root_path, notice: msg
    else
      redirect_to request.referer || root_path, alert: "You are not authorized to manage this ship."
    end
  end


  private

    # In your controller or helper method


  def event_ship_crew_params
    params.require(:event_ship_crew).permit(:event_ship_id, :role, :rsi_username)
  end

  def verify_rsi_username_exists(username)
    url = URI.parse("https://robertsspaceindustries.com/en/citizens/#{username}")
    request = Net::HTTP.new(url.host, url.port)
    request.use_ssl = (url.scheme == "https")
    response = request.request_head(url.path)
    response.code == '200'
  rescue StandardError
    false
  end
end