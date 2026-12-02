class EventShipCrew < ApplicationRecord
  belongs_to :user
  belongs_to :event_ship

  # Optional: Restrict specific roles
  ROLES = %w[Pilot Co-Pilot Payload-Specialist Engineer Technician Passenger].freeze

  validates :role, inclusion: { in: ROLES }, allow_nil: true
  validates :role, uniqueness: { scope: :event_ship_id, message: "is already taken on this ship" }, allow_nil: true, on: :create
  validates :user_id, uniqueness: { scope: :event_ship_id, message: "is already crew on this ship" }
  validate :one_place_per_event, on: :create

  private

  # A person is either a captain (their own ship) or crew on one ship, once per event.
  def one_place_per_event
    return unless user_id && event_ship

    event_id = event_ship.event_id
    if EventUser.exists?(event_id: event_id, user_id: user_id)
      errors.add(:base, "You're already flying your own ship in this event")
    elsif EventShipCrew.joins(:event_ship).where(event_ships: { event_id: event_id }, user_id: user_id)
                       .where.not(event_ship_id: event_ship_id).exists?
      errors.add(:base, "You're already crewing another ship in this event")
    end
  end
end