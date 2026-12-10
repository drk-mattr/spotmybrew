# Acortador spotmybrew.com/s/<code> con analíticas de clics. Privacidad: no se guardan IPs ni clics sueltos,
# solo totales por día; los visitantes del día (para contar únicos) son un hash que se borra al día siguiente.
class CreateShortLinks < ActiveRecord::Migration[8.0]
  def change
    create_table :short_links do |t|
      t.string :code, null: false, limit: 12
      t.string :path, null: false, limit: 300
      t.string :channel, null: false, default: "", limit: 20
      t.references :user, foreign_key: { on_delete: :nullify }
      t.integer :clicks_count, null: false, default: 0
      t.datetime :last_clicked_at
      t.timestamps
    end
    add_index :short_links, :code, unique: true
    add_index :short_links, %i[user_id path channel], unique: true, nulls_not_distinct: true

    create_table :short_link_daily_stats do |t|
      t.references :short_link, null: false, foreign_key: { on_delete: :cascade }, index: false
      t.date :day, null: false
      t.integer :clicks, null: false, default: 0
      t.integer :uniques, null: false, default: 0
      t.integer :app_opens, null: false, default: 0
      t.integer :previews, null: false, default: 0
    end
    add_index :short_link_daily_stats, %i[short_link_id day], unique: true
    add_index :short_link_daily_stats, :day

    # Desglose por día: via (app/web), platform (ios/android/desktop), country (ISO), referrer (dominio).
    create_table :short_link_daily_counts do |t|
      t.references :short_link, null: false, foreign_key: { on_delete: :cascade }, index: false
      t.date :day, null: false
      t.string :dimension, null: false, limit: 10
      t.string :value, null: false, limit: 60
      t.integer :clicks, null: false, default: 0
    end
    add_index :short_link_daily_counts, %i[short_link_id day dimension value], unique: true, name: "index_short_link_daily_counts_unique"
    add_index :short_link_daily_counts, %i[day dimension]

    create_table :short_link_visitors do |t|
      t.references :short_link, null: false, foreign_key: { on_delete: :cascade }, index: false
      t.date :day, null: false
      t.string :digest, null: false, limit: 32
    end
    add_index :short_link_visitors, %i[short_link_id day digest], unique: true, name: "index_short_link_visitors_unique"
    add_index :short_link_visitors, :day
  end
end
