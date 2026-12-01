# Codex timeline eras: the themed horizontal bands (Encarta-style) drawn behind timeline entries.
# Years are Star Citizen years (real year + Codex::Calendar::OFFSET). end_year NULL means the era is ongoing.
class CreateTimelineEras < ActiveRecord::Migration[7.0]
  def change
    create_table :timeline_eras do |t|
      t.string :name, null: false
      t.string :caption
      t.integer :start_year, null: false
      t.integer :end_year
      t.integer :lane, null: false, default: 0
      t.string :color
      t.integer :position, null: false, default: 0
      t.string :slug, null: false

      t.timestamps
    end

    add_index :timeline_eras, :slug, unique: true
    add_index :timeline_eras, :start_year
  end
end
