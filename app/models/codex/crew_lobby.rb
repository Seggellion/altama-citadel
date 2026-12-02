module Codex
  # The join-crew page (/join_crew/:username): a captain's ships on upcoming events, their crews,
  # and what the signed-in viewer can do on each ship (board it, leave it, or manage it as host).
  class CrewLobby
    Ship = Struct.new(:event_ship, :event, :model, :fid, :name, :crew, :open_roles, :state, :membership,
                      keyword_init: true) do
      def label
        fid.present? ? "ALT-#{fid}" : "-"
      end
    end

    attr_reader :host, :viewer

    def initialize(host, viewer)
      @host = host
      @viewer = viewer
    end

    def host_name
      Invite.display_name(host)
    end

    # [[event, [Ship, ...]], ...] ordered by start date.
    def events
      @events ||= event_ships.group_by(&:event).sort_by { |event, _| [event.start_date || Time.current, event.id] }
                             .map { |event, ships| [event, ships.map { |ship| build(ship) }] }
    end

    def ship_count
      events.sum { |_, ships| ships.size }
    end

    def crew_count
      events.sum { |_, ships| ships.sum { |ship| ship.crew.size } }
    end

    def viewer_is_host?
      viewer && viewer.id == host.id
    end

    private

    def event_ships
      EventShip.joins(:usership, :event)
               .where(userships: { user_id: host.id })
               .where("events.start_date >= ?", Date.current.beginning_of_day)
               .includes(:event, { event_ship_crews: :user }, usership: :ship)
               .to_a
    end

    def build(event_ship)
      event = event_ship.event
      crews = event_ship.event_ship_crews.sort_by(&:created_at)
      membership = viewer && crews.find { |crew| crew.user_id == viewer.id }
      Ship.new(
        event_ship: event_ship,
        event: event,
        model: event_ship.usership&.ship&.model || event_ship.ship,
        fid: event_ship.usership&.fid.presence || event_ship.ship_fid,
        name: event_ship.usership&.ship_name.presence || event_ship.ship_name,
        crew: crews,
        open_roles: EventShipCrew::ROLES - crews.map(&:role),
        membership: membership,
        state: state_for(event, event_ship, crews, membership)
      )
    end

    # :host, :aboard, :elsewhere (viewer already flies or crews another ship in this event),
    # :started, :full (every station taken) or :open.
    def state_for(event, event_ship, crews, membership)
      return :host if viewer_is_host?
      return :aboard if membership
      return :elsewhere if viewer && placed_in_event?(event)
      return :started if event.started?
      return :full if (EventShipCrew::ROLES - crews.map(&:role)).empty?

      :open
    end

    def placed_in_event?(event)
      placement(event).present?
    end

    public

    # Where the viewer already is in an event other than on this captain's ship:
    # [:captain, EventUser], [:crew, EventShipCrew] or nil.
    def placement(event)
      return nil unless viewer

      @placement ||= {}
      return @placement[event.id] if @placement.key?(event.id)

      @placement[event.id] =
        if (event_user = EventUser.find_by(event_id: event.id, user_id: viewer.id))
          [:captain, event_user]
        elsif (crew = EventShipCrew.joins(:event_ship).find_by(event_ships: { event_id: event.id }, user_id: viewer.id))
          [:crew, crew]
        end
    end
  end
end
