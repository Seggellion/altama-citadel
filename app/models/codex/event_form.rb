module Codex
  # Backs the Codex timeline's event panel: the "New event / series" wizard and the event edit
  # tabs. Validates the input (Event itself has no validations) and creates or updates the
  # Event / EventSeries records.
  #
  # Dates arrive as datetime-local values with no zone; they are read in time_zone (the viewer's
  # zone, sent by the form) and stored as UTC instants. See Codex::EventTime.
  class EventForm
    include ActiveModel::Model
    include ActiveModel::Attributes

    KINDS = %w[event series].freeze
    # Event types the Codex offers (Event#event_type has no enum): blank = org event, 1 = Conquest.
    EVENT_TYPES = { "Org event" => nil, "Conquest" => 1 }.freeze
    MAX_SERIES_DATES = 52

    attribute :kind, :string, default: "event"
    attribute :title, :string
    attribute :event_type, :integer
    attribute :description, :string
    attribute :open, :boolean, default: true
    attribute :maximum_attendees, :integer
    attribute :keyword_required, :string
    attribute :capture_limit, :float
    attribute :tournament_id, :integer
    attribute :must_join_all, :boolean, default: true

    # Series dates: [{ "start_date" => Time, "title" => String }, ...]
    attr_reader :series_rows, :start_date, :time_zone

    validates :kind, inclusion: { in: KINDS }
    validates :title, presence: true, length: { maximum: 120 }
    validates :start_date, presence: { message: "is required" }, if: :event?
    validates :maximum_attendees, numericality: { only_integer: true, greater_than: 0 }, allow_nil: true
    validates :capture_limit, numericality: { greater_than_or_equal_to: 0 }, allow_nil: true
    validate :series_rows_valid, if: :series?

    def self.from_event(event, time_zone: nil)
      new(time_zone: time_zone, kind: "event", title: event.title, event_type: event.event_type, description: event.description,
          start_date: event.start_date, open: event.open.nil? ? false : event.open,
          maximum_attendees: event.maximum_attendees, keyword_required: event.keyword_required,
          capture_limit: event.capture_limit, tournament_id: event.tournament_id)
    end

    def initialize(attributes = {})
      attributes = attributes.to_h.stringify_keys
      # The zone first: start_date and the series rows are read in it.
      self.time_zone = attributes.delete("time_zone")
      rows = attributes.delete("series_rows")
      start = attributes.delete("start_date")
      super(attributes)
      self.start_date = start
      self.series_rows = rows
    end

    def assign_attributes(attributes)
      attributes = attributes.to_h.stringify_keys
      self.time_zone = attributes.delete("time_zone") if attributes.key?("time_zone")
      self.start_date = attributes.delete("start_date") if attributes.key?("start_date")
      super(attributes)
    end

    # An IANA zone name ("Europe/London"); unknown or blank falls back to the org zone (Pacific).
    def time_zone=(name)
      @time_zone = Codex::EventTime.zone_for(name) || Codex::EventTime.org_zone
    end

    def start_date=(value)
      @start_date = parse_time(value)
    end

    def series_rows=(rows)
      rows = rows.values if rows.is_a?(Hash) # params as {"0" => {...}}
      @series_rows = Array(rows).map do |row|
        row = row.to_h.stringify_keys
        { "start_date" => parse_time(row["start_date"]), "title" => row["title"].to_s.strip,
          "raw_start_date" => row["start_date"].to_s }
      end
      # Drop rows left completely empty (e.g. an added row the user never filled in).
      @series_rows.reject! { |row| row["start_date"].nil? && row["title"].blank? && row["raw_start_date"].blank? }
    end

    def event?
      kind == "event"
    end

    def series?
      kind == "series"
    end

    # Creates the event (or the series and its events). Returns the first event, or nil if invalid.
    def create(owner:)
      return nil unless valid?

      ActiveRecord::Base.transaction do
        if event?
          Event.create!(event_attributes.merge(start_date: start_date, owner_id: owner.id, staff_code: new_staff_code))
        else
          series = EventSeries.create!(title: title, must_join_all: must_join_all)
          events = series_rows.each_with_index.map do |row, index|
            Event.create!(event_attributes.merge(
              title: row["title"].presence || "#{title} #{index + 1}", start_date: row["start_date"],
              event_series_id: series.id, owner_id: owner.id, staff_code: new_staff_code
            ))
          end
          events.min_by(&:start_date)
        end
      end
    end

    # Updates an existing event. Returns true on success.
    def update(event)
      self.kind = "event"
      return false unless valid?

      event.update!(event_attributes.merge(start_date: start_date))
      true
    end

    def series_row_error(index)
      errors[:"series_rows_#{index}"].first
    end

    private

    def event_attributes
      { title: title, event_type: event_type, description: description.presence, open: open,
        maximum_attendees: maximum_attendees, keyword_required: keyword_required.presence,
        capture_limit: capture_limit, tournament_id: tournament_id }
    end

    def series_rows_valid
      if series_rows.empty?
        errors.add(:series_rows, "need at least one date")
        return
      end
      if series_rows.size > MAX_SERIES_DATES
        errors.add(:series_rows, "can have at most #{MAX_SERIES_DATES} dates")
      end
      series_rows.each_with_index do |row, index|
        next if row["start_date"]

        errors.add(:"series_rows_#{index}", "needs a date")
        errors.add(:series_rows, "date #{index + 1} needs a date") unless errors.added?(:series_rows, "date #{index + 1} needs a date")
      end
    end

    def parse_time(value)
      Codex::EventTime.parse(value, time_zone || Codex::EventTime.org_zone)
    end

    def new_staff_code
      (0...5).map { ("a".."z").to_a.sample }.join
    end
  end
end
