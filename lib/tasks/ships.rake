namespace :ships do
  # Read-only report: hangar ships (userships) that share an owner, model and name (ignoring case
  # and extra spaces). Event sign-ups now reuse one of these, so duplicates only come from before.
  # Nothing is changed; merging is a separate, deliberate step.
  desc "List duplicate named ships per captain (read-only)"
  task duplicate_names: :environment do
    groups = Usership.where.not(ship_name: [nil, ""])
                     .group(:user_id, :ship_id, Arel.sql("lower(trim(regexp_replace(ship_name, '\s+', ' ', 'g')))"))
                     .having("COUNT(*) > 1")
                     .pluck(:user_id, :ship_id, Arel.sql("lower(trim(regexp_replace(ship_name, '\s+', ' ', 'g')))"), Arel.sql("array_agg(id ORDER BY id)"))
    if groups.empty?
      puts "No duplicate named ships."
      next
    end
    puts "#{groups.size} duplicate groups (#{groups.sum { |g| g[3].size - 1 }} extra ships):"
    groups.each do |user_id, ship_id, name, ids|
      user = User.find_by(id: user_id)
      counts = EventShip.where(usership_id: ids).group(:usership_id).count
      detail = ids.map { |id| "##{id} (#{counts[id] || 0} events)" }.join(", ")
      puts "#{user&.rsi_username || user&.username || user_id} · #{Ship.find_by(id: ship_id)&.model} · \"#{name}\": #{detail}"
    end
  end
end
