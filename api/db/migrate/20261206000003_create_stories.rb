# Stories (v7): foto o video corto que dura 24 h, con quién la vio. `story_daily_stats` guarda los totales por
# día para las métricas del superadmin (las stories y sus vistas se borran al expirar).
class CreateStories < ActiveRecord::Migration[8.0]
  def change
    create_table :stories do |t|
      t.references :user, null: false, index: false, foreign_key: { on_delete: :cascade }
      t.string :media_type, null: false, limit: 10
      t.integer :duration_ms
      t.string :caption, limit: 200
      t.references :cafe, foreign_key: { on_delete: :nullify }
      t.string :drink, limit: 60
      t.datetime :expires_at, null: false
      t.integer :views_count, null: false, default: 0
      t.timestamps
    end
    add_index :stories, %i[user_id expires_at]
    add_index :stories, :expires_at

    create_table :story_views do |t|
      t.references :story, null: false, index: false, foreign_key: { on_delete: :cascade }
      t.references :user, null: false, foreign_key: { on_delete: :cascade }
      t.datetime :viewed_at, null: false
    end
    add_index :story_views, %i[story_id user_id], unique: true

    create_table :story_daily_stats do |t|
      t.date :day, null: false
      t.integer :stories, null: false, default: 0
      t.integer :views, null: false, default: 0
    end
    add_index :story_daily_stats, :day, unique: true

    add_foreign_key :messages, :stories, on_delete: :nullify
    add_index :messages, :story_id, where: "story_id IS NOT NULL"

    # Push de mensajes en la bitácora: kind "message" (los de avisos quedan null).
    add_column :push_deliveries, :kind, :string, limit: 20
  end
end
