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

        # Events that can be placed on the Codex timeline's org events band (every event_type;
        # events without a start_date are left off).
        def self.timeline_dated
            where.not(start_date: nil)
        end

        def toggle_open
            if self.open.nil? || self.open == false
                self.update!(open:true)
            else
                self.update!(open:false)
            end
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
