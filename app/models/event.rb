class Event < ApplicationRecord
    has_many :control_points
    has_many :event_users, :dependent => :destroy
    has_many :event_ships, :dependent => :destroy

        def capture_limit_seconds
            capture_limit = Event.find_by_id(self.id).capture_limit
            capture_limit * 60
        end

        def series_title
            EventSeries.find_by_id(self.event_series_id)&.title
        end

        # Timeline columns: one per year from the earliest to the latest dated event.
        # Events without a start_date cannot be placed on the timeline and are ignored.
        def self.timeline_dated
            where.not(start_date: nil)
        end

        def self.timeline_first_year
            (timeline_dated.minimum(:start_date) || Time.current).year
        end

        def self.timeline_last_year
            (timeline_dated.maximum(:start_date) || Time.current).year
        end

        # Events (of every event_type) whose start_date falls in the column at year_index,
        # where index 0 is timeline_first_year. first_year may be passed to avoid re-querying.
        def self.timeline_events(year_index, first_year = timeline_first_year)
            year = first_year + year_index
            timeline_dated
                .where(start_date: Time.zone.local(year).all_year)
                .order(start_date: :asc)
        end

        def toggle_open
            if self.open.nil? || self.open == false
                self.update!(open:true)
            else
                self.update!(open:false)
            end
        end

        def self.totalYears
            timeline_last_year - timeline_first_year + 1
        end

        def started?
            return false if start_date.nil?

            Time.now > start_date
        end

        def filteredFleet(user)
            
            return false unless keyword = self.keyword_required
            userships =    Usership.where(user_id:user.id, show_information:true)
            userships.select { |item| item.fid[0..1].to_s.include?(keyword)}
            
        end

        def joined?(user)
            current_user = User.find_by_id(user)
            event = Event.find_by_id(self.id)
            
            return true if EventUser.find_by(user_id: current_user.id, event_id: event.id)
        end
end
