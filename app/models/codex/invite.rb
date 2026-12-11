module Codex
  # Everything the event invite page (codex#invite, /invite/:id) shows about one event, seen by one
  # signed-in viewer: the roster of captains and their crews, captain spots (the event's limit is on
  # ships; crew are unlimited), sign-up state, series and which ship models the event accepts.
  class Invite
    # rsi_verified: the person passed the account-level RSI verify (User#rsi_verify).
    Crew = Struct.new(:name, :role, :user_id, :rsi_verified, keyword_init: true)
    Captain = Struct.new(:user, :name, :rsi_username, :ship_fid, :ship_model, :ship_name, :event_ship_id, :crew,
                         :rsi_verified, keyword_init: true) do
      def label
        ship_fid.present? ? "ALT-#{ship_fid}" : "-"
      end

      def ship_label
        [ship_model, ship_name.presence && "\"#{ship_name}\""].compact.join(" ").presence || label
      end
    end

    attr_reader :event, :viewer

    def self.load(id, viewer)
      event = Event.includes(event_users: :user, event_ships: { event_ship_crews: :user }).find_by(id: id)
      event && new(event, viewer)
    end

    def initialize(event, viewer)
      @event = event
      @viewer = viewer
    end

    def self.display_name(user)
      return "Unknown" unless user

      user.rsi_username.presence || user.username.presence || "Citizen ##{user.id}"
    end

    def host
      return @host if defined?(@host)

      @host = event.owner_id && User.find_by(id: event.owner_id)
    end

    def host_name
      host && self.class.display_name(host)
    end

    def roster
      @roster ||= event.event_users.sort_by(&:created_at).map do |event_user|
        ships = event.event_ships.select { |ship| ship.event_user_id == event_user.id }
        ship = ships.first
        Captain.new(
          user: event_user.user,
          name: self.class.display_name(event_user.user),
          rsi_username: event_user.user&.rsi_username.presence,
          ship_fid: event_user.ship_fid.presence || ship&.ship_fid,
          ship_model: ship&.ship,
          ship_name: ship&.ship_name,
          event_ship_id: ship&.id,
          rsi_verified: event_user.user&.rsi_verify == true,
          crew: ships.flat_map(&:event_ship_crews).map do |crew|
            Crew.new(name: self.class.display_name(crew.user), role: crew.role, user_id: crew.user_id,
                     rsi_verified: crew.user&.rsi_verify == true)
          end
        )
      end
    end

    def captain_count
      roster.size
    end

    def crew_count
      roster.sum { |captain| captain.crew.size }
    end

    # Everyone going: captains plus their crews.
    def attendee_count
      captain_count + crew_count
    end

    # The event's limit is on captains (ships). Crew are unlimited. The limit is stored in the
    # events.maximum_attendees column, which predates this meaning.
    def capacity
      event.maximum_attendees.to_i.positive? ? event.maximum_attendees : nil
    end

    def seats_left
      capacity && [capacity - captain_count, 0].max
    end

    def fill_percent
      return 0 unless capacity

      [(captain_count * 100.0 / capacity).round, 100].min
    end

    # Every captain spot is taken. People can still join a ship as crew.
    def full?
      !capacity.nil? && captain_count >= capacity
    end

    # Ships on the roster that a viewer could board as crew.
    def boardable_captains
      roster.select { |captain| captain.event_ship_id && captain.user&.id != viewer&.id }
    end

    def crew_open?
      !started? && !joined? && boardable_captains.any?
    end

    def started?
      event.started?
    end

    def viewer_captain
      viewer && roster.find { |captain| captain.user&.id == viewer.id }
    end

    def viewer_crew?
      viewer && roster.any? { |captain| captain.crew.any? { |crew| crew.user_id == viewer.id } }
    end

    def joined?
      viewer_captain.present? || viewer_crew?
    end

    # :joined, :started, :full (no captain spots; crew still possible) or :open.
    # Decides what the sign-up panel shows.
    def state
      return :joined if joined?
      return :started if started?
      return :full if full?

      :open
    end

    def series
      return @series if defined?(@series)

      @series = event.event_series_id && EventSeries.find_by(id: event.event_series_id)
    end

    def series_events
      return [] unless series

      @series_events ||= Event.where(event_series_id: series.id).order(:start_date, :id).to_a
    end

    def must_join_all?
      series&.must_join_all == true
    end

    # How long an event's invite page stays up after its start before a plain visit moves on to
    # the next event in the series, so the countdown always shows the event people are heading for.
    MOVE_ON_AFTER = 2.hours

    # The events a captain is signed up for when they join this one: the series' events that haven't
    # started yet (must-join-all) or just this event. Past dates are never joined.
    def join_events
      events = must_join_all? ? series_events : [event]
      events.reject(&:started?)
    end

    # The first event in the series, after this one, that hasn't started yet.
    def next_series_event
      return @next_series_event if defined?(@next_series_event)

      @next_series_event = series_events.find do |other|
        other.id != event.id && other.start_date && !other.started? &&
          (event.start_date.nil? || other.start_date >= event.start_date)
      end
    end

    # When the invite page sends visitors on to the next event: MOVE_ON_AFTER past the start, if the
    # series has an event still to come. nil when it never moves on.
    def move_on_at
      event.start_date && next_series_event && event.start_date + MOVE_ON_AFTER
    end

    def move_on?
      move_on_at.present? && Time.current >= move_on_at
    end

    # Ship models a captain may bring. An event without a ship keyword accepts any ship.
    def eligible_ships
      @eligible_ships ||= begin
        ships = Ship.order(:model).to_a
        keyword = event.keyword_required.presence
        keyword ? ships.select { |ship| ship.model.present? && ship.code == keyword } : ships
      end
    end

    def ship_requirement
      return "Any ship" if event.keyword_required.blank?

      models = eligible_ships.map(&:model).uniq
      return "Ship code #{event.keyword_required}" if models.empty?

      models.size > 3 ? "#{models.first(3).join(', ')} +#{models.size - 3} more" : models.join(", ")
    end
  end
end
