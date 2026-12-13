module Codex
  # Crew follow their captain through an event series: joining a captain's ship on one event in a
  # series boards the same captain's ship on every later series event that hasn't started, and
  # leaving (or being removed) takes them off those too. Past events are never changed.
  module SeriesCrew
    module_function

    # The same captain's ships on the other not-yet-started events of the series.
    def sibling_ships(event_ship)
      event = event_ship.event
      return EventShip.none unless event&.event_series_id

      captain_id = captain_id_for(event_ship)
      return EventShip.none unless captain_id

      later_events = Event.where(event_series_id: event.event_series_id).where.not(id: event.id)
                          .where("start_date > ?", Time.current)
      EventShip.where(event_id: later_events.select(:id))
               .where(event_user_id: EventUser.where(user_id: captain_id).select(:id))
    end

    # Boards `crew`'s person onto the captain's other upcoming series ships, keeping their role
    # where it's free (otherwise the first free role, or none). Places they can't take (already a
    # captain or on another ship that event) are skipped. Returns the EventShipCrews created.
    def board_series!(crew)
      sibling_ships(crew.event_ship).includes(:event_ship_crews).filter_map do |ship|
        next if ship.event_ship_crews.any? { |other| other.user_id == crew.user_id }

        taken = ship.event_ship_crews.map(&:role)
        role = crew.role && [crew.role, *EventShipCrew::ROLES].find { |r| !taken.include?(r) }
        record = ship.event_ship_crews.new(user_id: crew.user_id, role: role)
        record if record.save
      end
    end

    # Takes `crew`'s person off the captain's other upcoming series ships. Returns how many.
    def leave_series!(crew)
      EventShipCrew.where(user_id: crew.user_id, event_ship_id: sibling_ships(crew.event_ship).select(:id))
                   .destroy_all.size
    end

    # Brings existing records in line: every crew member on a series event is boarded onto their
    # captain's upcoming series ships. Safe to run again. Returns the EventShipCrews created.
    def sync_all!
      series_ship_ids = EventShip.where(event_id: Event.where.not(event_series_id: nil).select(:id)).select(:id)
      EventShipCrew.where(event_ship_id: series_ship_ids).includes(:event_ship).order(:created_at)
                   .flat_map { |crew| board_series!(crew) }
    end

    def captain_id_for(event_ship)
      EventUser.where(id: event_ship.event_user_id).pick(:user_id) || event_ship.usership&.user_id
    end
  end
end
