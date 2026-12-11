class CodexController < ApplicationController
  # before_action :require_login, except: [:find_article]  
  before_action :task_manager, except: [:join_crew, :join_crew_task, :invite, :invite_task, :event_join, :event_leave, :verify_username] 
  #before_action :authenticate_user!, only: [:invite]


  API_BASE = 'https://api.gallog.co/v1/commodities'.freeze
  include CommodityConstants

  def populate_commodity    
    commodities.each do |commodity|
      commodity_data = commodity_data_for(commodity)
      
      handle_locations(commodity, commodity_data['data']['buyLocations'])
      handle_locations(commodity, commodity_data['data']['sellLocations'])
    end
    redirect_to root_path
  end

  ## stuff for link invite

  def invite
    # Two hours after an event in a series starts, its invite link moves on to the next event, so
    # the countdown stays accurate. ?past=1 (the Briefing schedule's links) keeps the past event.
    if params[:past].blank? && (event = Event.find_by(id: params[:id]))
      upcoming = Codex::Invite.new(event, nil)
      if upcoming.move_on?
        flash[:notice] = "#{event.title} has ended. Here's the next event in #{upcoming.series.title}."
        redirect_to invite_path(id: upcoming.next_series_event.id) and return
      end
    end

    unless user_signed_in?
      # Discord sign-in brings them back here (Users::OmniauthCallbacksController#discord).
      session[:event_id_for_signup] = params[:id]
      # Link unfurlers (Discord, Slack, X, Facebook) are never signed in: give them the share tags.
      @invite = Codex::Invite.load(params[:id], nil)
      render 'auto_redirect_to_discord' and return
    end

    session.delete(:event_id_for_signup)
    @invite = Codex::Invite.load(params[:id], current_user)
    render 'invite_missing', status: :not_found and return unless @invite

    @event = @invite.event
    @event_user = EventUser.new
  end


  
# /join_crew/:username: a captain's ships on upcoming events, which anyone can board as crew.
def join_crew
  # Links normally carry the captain's RSI handle; a Discord username works too.
  handle = params[:username].to_s.downcase
  host = User.where('lower(rsi_username) = ?', handle).first || User.where('lower(username) = ?', handle).first

  unless user_signed_in?
    # Discord sign-in brings them back here (Users::OmniauthCallbacksController#discord).
    session[:captain] = params[:username]
    @crew_lobby = host && Codex::CrewLobby.new(host, nil) # share tags for link previews
    render 'auto_redirect_to_discord' and return
  end

  session.delete(:captain)
  unless host
    @missing_title = "Join Crew"
    @missing_message = "No captain with the RSI handle \"#{params[:username]}\" was found. Check the link with the captain."
    render 'invite_missing', status: :not_found and return
  end
  @crew_lobby = Codex::CrewLobby.new(host, current_user)
end

def thank_you
    # You can set variables here if you want to display them (e.g., @user = current_user)
  end

def event_join
  current_event = Event.find_by_id(params.dig(:event_user, :event_id))
  return redirect_to(root_path, alert: "That event no longer exists.") unless current_event
  unless user_signed_in?
    session[:event_id_for_signup] = current_event.id
    return redirect_to(invite_path(id: current_event.id))
  end

  # Re-check on the server what the invite page showed: the production error handler turns any
  # exception here (a duplicate EventUser, a missing ship) into a blank page.
  invite = Codex::Invite.new(current_event, current_user)
  back = invite_path(id: current_event.id)
  return redirect_to(back, notice: "You're already on the roster.") if invite.joined?
  return redirect_to(back, alert: "This event has already started.") if invite.started?
  return redirect_to(back, alert: "All captain spots are taken. You can still join a ship's crew.") if invite.full?

  ship_id = params[:ship_id].to_s
  ship_name = params.dig(:event_user, :ship_name).to_s.strip
  unless invite.eligible_ships.any? { |ship| ship.id.to_s == ship_id }
    return redirect_to(back, alert: "Pick a ship model this event accepts.")
  end
  return redirect_to(back, alert: "Give your ship a name.") if ship_name.blank?
  # The roster's RSI handles are what the host sends Star Citizen party invites to, so a handle
  # added here must exist on the RSI site (same check as the crew form). A handle already on the
  # account is kept as it is.
  if current_user.rsi_username.blank?
    handle = params.dig(:event_user, :rsi_username).to_s.strip
    return redirect_to(back, alert: "Enter your RSI handle.") if handle.blank?
    unless Codex::RsiHandle.exists?(handle)
      return redirect_to(back, alert: "RSI handle '#{handle}' wasn't found on the RSI site. Check the spelling.")
    end
    begin
      current_user.update!(rsi_username: handle)
    rescue ActiveRecord::RecordInvalid, ActiveRecord::RecordNotUnique
      return redirect_to(back, alert: "The RSI handle '#{handle}' is already linked to another account.")
    end
  end

  params[:event_user][:user_id] = current_user.id
  # Reuse the captain's ship of that model and name, so the ship keeps one history across events.
  usership = Codex::Captaincy.find_or_create_usership(current_user, Ship.find(ship_id), ship_name)

  # Past dates in a series are never joined.
  events = invite.join_events
  ActiveRecord::Base.transaction do
    events.each do |event|
      next if EventUser.exists?(user_id: current_user.id, event_id: event.id)

      event_user = create_event_user(usership, event)
      create_event_ship(event_user, usership, event)
      update_user_stats
    end
  end
  TaskManager.find_or_create_by(user_id: current_user.id)
  redirect_to back, notice: "You're in! See you at #{current_event.title}."
end

# DELETE /event_leave: a captain retires from an event (and the rest of a must-join-all series).
# Their crew lose their places; the ship itself stays in the hangar with its history.
def event_leave
  event = Event.find_by_id(params[:event_id])
  return redirect_to(root_path, alert: "That event no longer exists.") unless event
  back = request.referer.presence || invite_path(id: event.id)
  return redirect_to(back, alert: "Sign in first.") unless user_signed_in?
  return redirect_to(back, alert: "This event has already started, so you can't retire from it now.") if event.started?
  unless EventUser.exists?(user_id: current_user.id, event_id: event.id)
    return redirect_to(back, notice: "You aren't a captain on this event.")
  end

  result = Codex::Captaincy.retire!(current_user, event)
  message = if result[:events].size > 1
              "You've retired as captain from #{result[:events].size} events in this series."
            else
              "You've retired as captain from #{event.title}."
            end
  message += " #{result[:crew_removed]} crew lost their places." if result[:crew_removed].positive?
  redirect_to back, notice: message
end




  

  def verify_username
    rsi_username = params[:rsi_username]

    @username_exists = Codex::RsiHandle.exists?(rsi_username)

    respond_to do |format|
    format.json { render json: { exists: @username_exists } }
    #  format.turbo_stream {
    #    render turbo_stream: turbo_stream.replace("username_verification_result", partial: "codex/verify_username")
    #  }

    format.turbo_stream do
      render turbo_stream: turbo_stream.append("username_verification_result", partial: "codex/verify_username")
    end

    format.html { redirect_to action: :index, notice: "Verified username." }
    format.turbo_stream
   #format.turbo_stream
    #format.html { render plain: "HTML format not supported for this action" }
    end
  end
  
  def verify_rsi_username_exists(username)
    Codex::RsiHandle.exists?(username)
  end
    # end of stuff for invite link feature

    def close_codex_window
        task = @all_tasks.find_by(name: "Codex" )        
        task.update(state:'')
        redirect_to root_path
    end

    def close_find_window
      task = @all_tasks.find_by(name: "Codex" )
      existing_state = task.state
      split_state = existing_state.split('|')
       split_state.delete("find")
      states_string =  split_state.join('|')
      task.update(state:states_string)      
      redirect_to root_path
  end

    # Opens a random article as the single active Codex screen.
    def article
      task = @all_tasks.find_by(name: "Codex")
      random_article = Article.order("RANDOM()").first
      state_name = "article|#{random_article&.id}"

      task&.update(state: state_name)
      redirect_to root_path
    end

    def show_article
    
  
      task = @all_tasks.find_by(name: "Codex" )
      article_id = params[:id]
      state_name = "article|" + article_id
  
      task.update(state:state_name)
      redirect_to root_path
    end


    def back_article
    
      task = @all_tasks.find_by(name: "Codex" )
      state_name = "article|" 
      task.update(state:state_name)
      redirect_to root_path
    end

    def find_article
      
      task = @all_tasks.find_by(name: "Codex" )
      existing_state = task.state
      split_state = existing_state.split('|')
      #added_state = Array["find"]
     # new_state = split_state + added_state
     unless split_state.include?("find")      
      new_state = split_state.insert(1,"find")
      states_string = new_state.join('|')

      task.update(state:states_string)
      
     end


      
      #state_name = "article|" 

      puts task.state
      puts "----------------"

      respond_to do |format|
        format.html { redirect_to root_path }
      end
      
    end

def create_dossier
  @all_tasks.update_all(view: '')
Task.create(task_manager_id: @task_manager.id, name: "Codex", state: "article|makedossier", view:'fullscreen')


     redirect_to root_path

end

def edit_article
  task = @all_tasks.find_by(name: "Codex" )
    article_id = params[:id]
   
     state_name = "article|edit#" + article_id
     task.update(state:state_name)
     redirect_to root_path
end



def populate_locations
  url = 'https://api.gallog.co/v1/tradeports'
  response = URI.open(url).read
  json = JSON.parse(response)
  json["data"]["tradeports"].each do |key, value|
    system_name = key["systemName"]
    object_name = key["objectName"]
    location_name = key["name"]
    unless Location.find_by_name(system_name)
      Location.create(name: system_name,location_type: "star" )
      Article.create(title:system_name, article_type: 'location', user_id: current_user.id, location: system_name)
    end
    unless Location.find_by_name(object_name)
      Location.create(name: object_name,system: system_name, parent: object_name )
      Article.create(title:object_name, article_type: 'location', user_id: current_user.id, location: object_name)
    end
    unless Location.find_by_name(location_name)
      Location.create(name:  location_name, trade_port: true, system: system_name, parent: object_name)
      Article.create(title: location_name, article_type: 'location', user_id: current_user.id, location: location_name)
    end
  end
redirect_to root_path
end

def destroy_all_commodity
  Commodity.destroy_all
  redirect_to root_path
end

def codex_data_processor
  task = @all_tasks.find_by(name: "Codex" )
    
     state_name = "data"
     task.update(state:state_name)
     redirect_to root_path
end

    def create_article

   #   @window_states =  []
    #  unless @all_tasks.find_by(name: "Codex" ).present?
    #    @window_states = @window_states + Array[state_name]
     # end

      task = @all_tasks.find_by(name: "Codex" )
   #   window_state_csv = task.state
      state_name = "article|create"
      
  #    unless window_state_csv.nil?
   #     @window_states = window_state_csv.split(',')
        # codex_states = window_state_csv.split('|')
    #  end  
      
   #   unless @window_states.include?(state_name)
    #      @window_states = @window_states + Array[state_name]
    #  end
    #  states_string = @window_states.join(',')
      
      task.update(state:state_name)
      redirect_to root_path

    end

    # The Codex task state holds the single active screen (as codex_back_article and
    # show_article already do), so the timeline replaces whatever screen was open.
    def timeline
        task = @all_tasks.find_by(name: "Codex")
        task&.update(state: "timeline")
        redirect_to root_path
    end


    private


def join_crew_task
  Task.new(
    name: "Join Crew",
    author: "N/A",
    icon: "default_icon.png",
    task_manager_id: nil, # or some default value
    state: "temporary",
    view: "default_view",
    memo_type: "N/A",
    memo_text: "This is a temporary task."
  )
end

    def invite_task
  Task.new(
    name: "Event Invite",
    author: "N/A",
    icon: "default_icon.png",
    task_manager_id: nil, # or some default value
    state: "temporary",
    view: "default_view",
    memo_type: "N/A",
    memo_text: "This is a temporary task."
    # You don't need to set id, created_at, or updated_at as they are handled automatically
  )
end


    def commodities
      JSON.parse(URI.open(API_BASE).read)['data']['commodities']
    end
  
    def commodity_data_for(commodity)
      JSON.parse(URI.open("#{API_BASE}/#{commodity['slug']}").read)
    end


  
    def event_user_params
      params.require(:event_user).permit(:rsi_username, :ship_name, :ship_id, :event_id, :user_id)
    end
  
  
    def handle_locations(commodity, locations)
      locations&.each do |location|
        handle_location(commodity, location)
      end
    end
  
    def handle_location(commodity, location)
      if location.nil?
        puts "Error: location is nil for commodity #{commodity['name']}"
        return
      end
      
      sell_price = location['sell'].to_i
      buy_price = location['buy'].to_i
      is_vice = Commodity.is_vice(commodity['name'])

      refresh_per_minute =  REFRESH_PER_MINUTE_MAPPING[commodity['name']] || 50
      max_inventory =  MAX_INVENTORY

      commodity_record = Commodity.find_or_initialize_by(name: commodity['name'], location: location['name'])
      if commodity_record.new_record? || commodity_record.sell != sell_price
        commodity_record.update(
          sell: sell_price,
          buy: buy_price,
          refreshPerMinute: refresh_per_minute,
          maxInventory: max_inventory,
          out_of_date:false,
          active:true,
          vice: is_vice,
          updated_at: location['timestamp']
        )
        create_article_if_not_exists(commodity['name'])
        create_commodity_stub(commodity_record, buy_price, sell_price)
      end
    end

    def commodity_exists?(name, timestamp, location_name, sell_price)
      Commodity.exists?(name: name, updated_at: timestamp, location: location_name, sell: sell_price)
    end
  
    def create_commodity_stub(commodity, buy_price, sell_price)
      CommodityStub.create(
        user_id: 1, 
        buy_price: buy_price, 
        sell_price: sell_price, 
        commodity_id: commodity.id
      )
    end

    def create_article_if_not_exists(title)
      return if Article.find_by_title(title)
  
      Article.create(title: title, article_type: 'commodity', user_id: current_user.id)
    end

    def create_event_user(usership, event)
      EventUser.create!(
        event_series_id: event.event_series_id, 
        usership_id: usership.id, 
        event_id: event.id, 
        user_id: current_user.id, 
        ship_fid: usership.fid
      )
    end
    
    def create_event_ship(event_user, usership, event)
      EventShip.create!(
        event_user_id: event_user.id,
        usership_id: usership.id,
        event_id: event.id,
        ship_fid: usership.fid,
        ship: usership.ship.model,
        ship_name: usership.ship_name
      )
    end
    
    def update_user_stats
      current_user.give_karma(200)
      current_user.give_fame(200)
    end

    def ship_attributes(ship)
      {
        ship_name: ship.alt_ship_name || ship.model,
        ship_image: ship.ship_image_primary,

      }
    end

    def find_or_create_usership_for_current_user(ship_id, ship_name)
     
      ship = Ship.find(ship_id)
      return nil if ship.nil?
    
      Usership.find_or_create_by(user_id: current_user.id,ship_id: ship.id, ship_name: ship_name) do |new_usership|
        new_usership.ship_name = ship_name.presence || ship.alt_ship_name || ship.model
        new_usership.model = ship.model
        new_usership.ship_id = ship.id
      end
    end

    def update_rsi_username_if_blank
      if current_user.rsi_username.blank?
        current_user.update(rsi_username: params[:event_user][:rsi_username])
      end
    end

end