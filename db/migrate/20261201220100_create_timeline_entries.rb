# Codex timeline entries: icon + caption events placed by Star Citizen year (month/day optional).
# Authored in db/timeline/*.yml and loaded with `bin/rails codex:timeline:import` (upsert by slug).
class CreateTimelineEntries < ActiveRecord::Migration[7.0]
  def change
    create_table :timeline_entries do |t|
      t.string :title, null: false
      t.string :caption
      t.integer :year, null: false
      t.integer :month
      t.integer :day
      t.references :timeline_era, foreign_key: { on_delete: :nullify }
      t.references :article, foreign_key: { on_delete: :nullify }
      t.integer :importance, null: false, default: 0
      t.boolean :published, null: false, default: true
      t.string :icon_path
      t.string :slug, null: false

      t.timestamps
    end

    add_index :timeline_entries, :slug, unique: true
    add_index :timeline_entries, [:published, :year]
  end
end
