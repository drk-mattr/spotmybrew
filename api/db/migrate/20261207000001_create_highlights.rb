# Destacadas (v8): colecciones de stories del autor (vivas o archivadas) fijas en su perfil.
class CreateHighlights < ActiveRecord::Migration[8.0]
  def change
    create_table :highlights do |t|
      t.references :user, null: false, index: false, foreign_key: { on_delete: :cascade }
      t.string :title, null: false, limit: 30
      t.references :cover_story, foreign_key: { to_table: :stories, on_delete: :nullify }
      t.integer :position, null: false, default: 0
      t.timestamps
    end
    add_index :highlights, %i[user_id position]

    create_table :highlight_items do |t|
      t.references :highlight, null: false, index: false, foreign_key: { on_delete: :cascade }
      t.references :story, null: false, foreign_key: { on_delete: :cascade }
      t.integer :position, null: false, default: 0
      t.datetime :created_at, null: false
    end
    add_index :highlight_items, %i[highlight_id story_id], unique: true
    add_index :highlight_items, %i[highlight_id position]
  end
end
