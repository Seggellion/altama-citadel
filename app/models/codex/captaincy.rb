module Codex
  # A captain's place on events: which of their hangar ships flies, and stepping down again.
  module Captaincy
    JOIN_REWARD = 200

    module_function

    # The captain's named ship, reused across events so it builds up a history (Usership#event_ships).
    # Names match ignoring case and surrounding/double spaces, on the same ship model. When older
    # duplicates exist, the one that has flown the most events wins (then the oldest). A new ship
    # is only created when the captain has no ship of that model with that name.
    def find_or_create_usership(user, ship, ship_name)
      name = ship_name.to_s.squish
      existing = Usership.where(user_id: user.id, ship_id: ship.id)
                         .where("lower(trim(userships.ship_name)) = ?", name.downcase)
                         .left_joins(:event_ships).group("userships.id")
                         .order(Arel.sql("COUNT(event_ships.id) DESC, userships.id ASC"))
                         .first
      return existing if existing

      Usership.create!(user_id: user.id, ship_id: ship.id, model: ship.model,
                       ship_name: name.presence || ship.alt_ship_name || ship.model)
    end

    # The captain's named ships that can fly an event, for suggesting names on the sign-up form.
    def named_ships(user, ships)
      return [] unless user

      Usership.where(user_id: user.id, ship_id: ships.map(&:id)).where.not(ship_name: [nil, ""])
              .order(:ship_name).to_a.uniq { |usership| [usership.ship_id, usership.ship_name.squish.downcase] }
    end

    # The events a captain leaves when they retire from `event`: every not-yet-started event of a
    # must-join-all series they're on, otherwise just this one.
    def retire_scope(user, event)
      series = event.event_series_id && EventSeries.find_by(id: event.event_series_id)
      events = series&.must_join_all ? Event.where(event_series_id: series.id).to_a : [event]
      events.reject(&:started?)
    end

    # Steps the captain down: their EventShip (and its crew list) and EventUser go, the join
    # reward is taken back, and the Usership stays so the ship keeps its history.
    # Returns { events: [Event], crew_removed: Integer }.
    def retire!(user, event)
      left = []
      crew_removed = 0
      ActiveRecord::Base.transaction do
        retire_scope(user, event).each do |each_event|
          event_user = EventUser.find_by(user_id: user.id, event_id: each_event.id)
          next unless event_user

          ships = EventShip.where(event_id: each_event.id, usership_id: Usership.where(user_id: user.id).select(:id))
          crew_removed += EventShipCrew.where(event_ship_id: ships.select(:id)).count
          ships.destroy_all
          event_user.destroy!
          left << each_event
        end
      end
      left.each do
        user.take_karma(JOIN_REWARD)
        user.take_fame(JOIN_REWARD)
      end
      { events: left, crew_removed: crew_removed }
    end
  end
end
