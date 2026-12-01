# Era-level icon for the Codex timeline: entries without their own icon fall back to their era's.
# Asset path like "codex/timeline/messer.png" (set by `bin/rails codex:timeline:import`).
class AddIconPathToTimelineEras < ActiveRecord::Migration[7.0]
  def change
    add_column :timeline_eras, :icon_path, :string
  end
end
