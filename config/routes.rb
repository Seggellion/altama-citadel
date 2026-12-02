Rails.application.routes.draw do
  jsonapi_resources :rfaapi
  jsonapi_resources :location
  jsonapi_resources :commodity
  jsonapi_resources :online

  resources :non_confidences
  resources :rule_proposals
  resources :categories
resources :event_ship_crews, only: [:create, :destroy]
post 'verify_username', to: 'event_ship_crews#verify_username'

  resources :trade_runs do
    patch :update_traderun_location, on: :member
  end
  resources :milk_runs
  resources :bots do
  resources :giveaways, only: %i[new show create edit update destroy]
    patch 'toggle_online', on: :member
    # Stream tab in ALTAMA.EXE (admin only): wallet session, fuelling accidents, OBS overlay link.
    resource :stream, only: [], controller: "stream_admin" do
      post :start_session
      post :update_balance
      post :end_session
      post :record_accident
      post :record_historic_accident
      post :void_accident
      post :rotate_overlay
      post :update_overlay
    end
    resources :extra_life_events, only: %i[show create update] do
      post :request_sync, on: :member
      resources :operators, only: %i[create destroy], controller: "extra_life_event_operators"
      resources :donations, only: [], controller: "extra_life_donations" do
        member do
          get :assign
          post :assign, action: :confirm_assign
          post :clear_assignment
          post :confirm_status
        end
      end
      resources :draw_attempts, only: [], controller: "extra_life_draw_attempts" do
        post :cancel, on: :member
      end
    end
  end
  resources :trade_sessions
  
  mount ActionCable.server => "/cable"

  constraints subdomain: "sos" do
    get "/" => "web#roadside_assistance"
   end

  resources :articles
  resources :departments do
    resources :users, only: :index
  end

  namespace :api do
    namespace :v1 do
      jsonapi_resources :userships
      resources :star_bitizen_races, only: [:index]
    end
  end




  resources :users, only: [:edit, :update]

  resources :positions
  resources :rules
  resources :user_position_histories
  resources :user_positions
  #resources :votes
  resources :position_nominations
  resources :org_roles
  resources :guildstones
  resources :locations
  resources :tasks
  resources :userships
  resources :manufacturers
  resources :event_records
  resources :event_teams
  resources :event_users
  resources :event_series
  resources :teams
  resources :events
  resources :ships
  resources :rfas
  resources :reviews
  resources :rfa_products
  resources :commodities
  resources :rewards
  resources :control_points
  resources :badges
  resources :user_badges
  resources :categories
  resources :rule_proposals
  resources :messages


  # Define your application routes per the DSL in https://guides.rubyonrails.org/routing.html
  devise_for :users, :controllers => { :omniauth_callbacks => "users/omniauth_callbacks", sessions: 'users/sessions' }
  # Defines the root path route ("/")
   
  root 'welcome#index', :constraints => { :subdomain => "ctd" }
  get 'desktop', to: 'desktop#index', :constraints => { :subdomain => "ctd" }
  get 'bootup', to: 'desktop#bootup', :constraints => { :subdomain => "ctd" }
  # get 'rfas', to: 'rfas#index'
  get 'conquest', to: 'conquest#index', :constraints => { :subdomain => "ctd" }

  resource :conquest do
    get 'staff', to: 'conquest#staff', :constraints => { :subdomain => "ctd" }
    get 'staff_edit', to: 'conquest#staff_edit', :constraints => { :subdomain => "ctd" }
  end

  post 'staff_code', to: 'conquest#staff_code',  as: :staff_code, :constraints => { :subdomain => "ctd" }
  get 'ship_components', to: 'ship_components#index'
  get 'conquest_event', to: 'conquest#show', :constraints => { :subdomain => "ctd" }
  get 'clear_conquest_records', to: 'event_records#clear_control_points'
  get 'stop_conquest', to: 'control_points#stop_conquest', :constraints => { :subdomain => "ctd" }
  get 'capture_conquest', to: 'control_points#capture_conquest', :constraints => { :subdomain => "ctd" }
  get 'conquest_overlay', to: 'conquest#overlay'
  # Public OBS Browser Source (read-only, token in the URL). /overlay/:token and /overlay/:token.json
  get 'overlay/:token', to: 'stream_overlays#show', as: :stream_overlay, constraints: { token: /[A-Za-z0-9_-]+/ }
  get 'cargo_manifest', to: 'cargo_manifest#welcome', :constraints => { :subdomain => "ctd" }
  get 'website_manager', to: 'website_manager#welcome'
  get 'my_hangar', to: 'my_hangar#index'
  get 'start_my_hangar', to: 'tasks#start_my_hangar'
  get 'my_hangar_import', to: 'hangardump#index'
  get 'my_hangar_add', to: 'my_hangar#add'
  get 'my_hangar_manage', to: 'my_hangar#manage'
  get 'my_hangar_all_fleet', to: 'my_hangar#all_fleet'
  get 'my_hangar_all_fleet_remove', to: 'my_hangar#all_fleet_remove'
  get 'my_hangar_destroy', to: 'my_hangar#clear_ships'
  get 'my_badges', to: 'badges#my_badges'
  get 'clear_memos', to: 'tasks#clear_memos'
  get 'my_hangar_view', to: 'my_hangar#view'
  get 'fleet_view', to: 'my_hangar#fleet_view'
  get 'users', to: 'desktop#users'
  get 'all_users', to: 'users#all_users'
  get 'roadside_assistance', to: 'web#roadside_assistance'
  get 'current_review', to: 'web#current_review'
  get 'rfa_location', to: 'web#show'
  get 'ship_view', to: 'desktop#ship_view_switch'
  get 'select_ship', to: 'desktop#index', :constraints => { :subdomain => "ctd" }
  get 'apply_role', to: 'guildstones#apply_role'
  #get 'vote', to: 'guildstones#vote'
  get 'killall', to:'tasks#killall'
  get 'start_guildstone', to:'tasks#start_guildstone'
  get 'guildstone_start_asl', to: 'guildstones#guildstone_start_asl'
  get 'guildstone_org_chart', to: 'guildstones#open_org_chart'
  get 'guildstone_all_applications', to: 'guildstones#all_applications'
  get 'guildstone_all_nominations', to: 'guildstones#all_nominations'
  
  get 'start_rfa_manager', to: 'tasks#start_rfa_manager'
  get 'rfas_online', to: 'rfas#online'
  get 'start_shell', to: 'tasks#start_shell'
  get 'start_codex', to: 'tasks#start_codex'
  post 'vim_command', to: 'vim#vim_command'

  get 'start_bot_manager', to: 'tasks#start_bot_manager'
  get 'start_asl', to: 'tasks#start_asl'
  get 'codex_timeline', to: 'codex#timeline'
  # Codex timeline event pull-out panel (view / create wizard / edit tabs), rendered in a Turbo Frame.
  scope 'codex', as: 'codex' do
    resources :events, controller: 'codex_events', only: %i[new create show edit update destroy]
    get 'event_series/:id/edit', to: 'codex_events#edit_series', as: :edit_event_series
    patch 'event_series/:id', to: 'codex_events#update_series', as: :event_series
  end
  get 'codex_article', to: 'codex#article'
  get 'codex_data_processor', to: 'codex#codex_data_processor'
  get 'codex_create_article', to: 'codex#create_article'
  get 'codex_edit_article', to: 'codex#edit_article'
  get 'codex_show_article', to: 'codex#show_article'
  get 'codex_back_article', to: 'codex#back_article'
  get 'codex_find_article', to: 'codex#find_article'
  get 'codex_dossier', to: 'codex#create_dossier'
  get 'verify_username', to: 'codex#verify_username'
  get '/invite/:id', to: 'codex#invite', as: 'invite'
  get 'join_crew/:username', to: 'codex#join_crew', as: :join_crew

  post '/event_join', to: 'codex#event_join', as: 'event_join'
  delete '/event_leave', to: 'codex#event_leave', as: 'event_leave'

get 'mission_confirmed', to: 'codex#thank_you', as: :mission_confirmed

  get 'close_find_window', to: 'codex#close_find_window'
  get 'close_codex_window', to: 'codex#close_codex_window'
  get 'join_event', to: 'event_users#join'
  get 'leave_event', to: 'event_users#leave'
  # Toggles sign-ups; PATCH only (it used to be a GET, so a link or prefetch could change data).
  patch 'open_event', to: 'events#open_event'
  get 'command', to: 'shell#command_entry'
  get 'acu_command', to: 'shell#acu_command_entry'
  get 'traderun_command', to: 'shell#traderun_command_entry'
  get 'start_location_manager', to:'tasks#start_location_manager'
  get 'start_ship_manager', to:'tasks#start_ship_manager'
  get 'rsi_user_list', to: 'desktop#rsi_user_list'
  get 'all_user_list', to: 'tasks#state_all_users'
  get 'root_user_list', to: 'tasks#state_root_users'
  get 'twitch_user_list', to: 'tasks#state_twitch_users'
  get 'discord_user_list', to: 'tasks#state_discord_users'
  get 'state_positions', to: 'tasks#state_positions'
  get 'all_state_positions', to: 'tasks#all_state_positions'
  get 'state_user_positions', to: 'tasks#state_user_positions'
  get 'initiate_ship_modal', to: 'tasks#state_ship_modal'
  get 'state_rules', to: 'tasks#state_rules'
  get 'filter_state', to: 'tasks#filter_state'
  get 'state_location_wizard', to: 'tasks#state_location_wizard'

  get 'state_location_edit', to: 'tasks#state_location_edit'
  get 'state_location_subitem', to:'tasks#state_location_subitem'
  get 'state_location_mainitem', to:'tasks#state_location_mainitem'
  get 'close_state_window', to: 'tasks#close_state_window'
  get 'close_last_window', to: 'tasks#close_last_window'
  get 'close_rules_window', to: 'tasks#close_rules_window'
  get 'close_user_position_window', to: 'tasks#close_user_position_window'
  get 'properties', to: 'tasks#properties'
  get 'profile', to: 'tasks#profile'
  get 'help', to: 'tasks#help'
  get 'rsi_activate', to: 'tasks#rsi_activate'
  get 'sync_altama', to: 'tasks#sync_altama'
  get 'bsod', to: 'desktop#bsod'
  get 'close_position_window', to: 'tasks#close_position_window'
  get 'taskbar_button', to: 'tasks#taskbar_button'
  get 'populate_commodity', to: 'codex#populate_commodity'
  get 'destroy_commodity', to: 'codex#destroy_all_commodity'
  get 'destroy_milk_run', to: 'milk_runs#destroy'
  get 'populate_locations', to: 'codex#populate_locations'
  get 'payout_streamchart', to: 'streamchart#payout'
  get 'milkruns_streamchart', to: 'streamchart#milk_run_profits'
  get 'traderuns_streamchart', to: 'streamchart#trade_run_profits'
  get 'star_bitizen_chart', to: 'streamchart#star_bitizen'
  get 'star_bitizen_chart_twitch/:twitch_username', to: 'streamchart#star_bitizen_twitch', as: 'star_bitizen_chart_twitch'
  
  get 'milkrun_profits', to: 'streamchart#milkrun_profits'
  get 'star_bitizen_runs_data', to: 'streamchart#star_bitizen_runs_data'
  get 'star_bitizen_chart_twitch_data/:twitch_id', to: 'streamchart#star_bitizen_twitch_data'
  
  get 'traderun_profits', to: 'streamchart#traderun_profits'

  get 'traderun/:username', to: 'trade_sessions#trade_runs', as: :traderun
  get 'milkrun/:username', to: 'trade_sessions#milk_runs', as: :milkrun

  get 'window_minimize', to: 'windows#minimize'
  get 'window_maximize', to: 'windows#maximize'
  get 'window_close', to: 'windows#close'

  get 'commodities_by_location', to: 'commodities#commodities_by_location'
  post 'deactivate_commodities', to: 'commodities#deactivate_commodities'

  get 'vote', to: 'guildstones#vote'
  get 'unvote', to: 'guildstones#unvote'
  get 'accept_nomination', to: 'position_nominations#accept'
  get 'reject_nomination', to: 'position_nominations#reject'
  
  # User stuff
  get 'display_preferences', to: 'desktop#display_preferences'
  get '/twitch/verify', to: 'users#twitch_verify'
  get '/twitch/redirect', to: 'users#twitch_redirect'
  post 'api_discord_users', to: 'users#discord_populate', as: :discord_populate
  post 'authenticate', to: 'users#auth', as: :auth
  post 'verify', to: 'users#verify', as: :verify
  post 'hangardump', to: 'hangardumps#create', as: :hangardump
  post 'activate', to: 'users#activate', as: :activate
  get 'user_status', to: 'users#user_status', as: :user_status
  #End User

# ASL portion
get 'state_asl_message', to: 'asl#state_asl_message'
get 'asl_add_user', to: 'asl#asl_add_user'
get 'asl_add_contact', to: 'asl#asl_add_contact'
get 'state_modals', to: 'tasks#state_modals'
get 'next_message', to: 'asl#state_asl_message_next'
get 'prev_message', to: 'asl#state_asl_message_prev'
get 'new_asl_message', to: 'asl#state_asl_message_new'
post 'send_friend_request', to: 'asl#send_friend_request'
post 'send_message', to: 'asl#send_message'

#End ASL


# Star bitizen portion

post 'shipments/json_request', to: 'shipments#json_request'
post 'exchange/json_request', to: 'acu_exchange#json_request'
post 'star_bitizen/json_request', to: 'star_bitizen#json_request'
post 'star_bitizen/buy_trade', to: 'star_bitizen#buy_trade'
post 'star_bitizen/sell_trade', to: 'star_bitizen#sell_trade'
post 'star_bitizen/profit', to: 'star_bitizen#profit_check'

#end Star Bitizen
post 'ship_components/assign_components', to: 'ship_components#assign_components'


end
