# Bebidas por lugar: el menú que van armando los check-ins. normalized_name (minúsculas, sin acentos)
# sirve para no duplicar "Latte"/"latte" en un lugar y para buscar dónde sirven una bebida.
# La búsqueda es LIKE '%palabra%' sin pg_trgm: no pide extensiones al usuario de la base y el volumen es chico.
class CreateDrinks < ActiveRecord::Migration[8.0]
  def change
    create_table :drinks do |t|
      t.references :cafe, null: false, index: false, foreign_key: { on_delete: :cascade }
      t.string :name, null: false, limit: 60
      t.string :normalized_name, null: false
      t.string :category, null: false, default: "coffee"
      t.integer :checkins_count, null: false, default: 0
      t.decimal :rating_avg, precision: 3, scale: 2
      t.references :created_by, foreign_key: { to_table: :users, on_delete: :nullify }
      t.timestamps
    end
    add_index :drinks, [ :cafe_id, :normalized_name ], unique: true
    add_index :drinks, :normalized_name, opclass: :text_pattern_ops

    add_reference :checkins, :drink, foreign_key: { on_delete: :nullify }
  end
end
