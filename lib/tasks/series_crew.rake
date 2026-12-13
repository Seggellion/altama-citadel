namespace :events do
  desc "Board crew onto their captain's ships on every upcoming event in the series (safe to re-run)"
  task sync_series_crew: :environment do
    created = Codex::SeriesCrew.sync_all!
    created.group_by { |crew| crew.event_ship.event }.each do |event, crews|
      puts "#{event.title} (#{event.id}): added #{crews.size} crew"
    end
    puts "Done: #{created.size} crew places added."
  end
end
