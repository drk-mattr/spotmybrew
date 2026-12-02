# Favoritos privados: lugares (Cafe) y bebidas de un lugar (Drink) que guarda cada usuario.
class CreateFavorites < ActiveRecord::Migration[8.0]
  def change
    create_table :favorites do |t|
      t.references :user, null: false, index: false, foreign_key: { on_delete: :cascade }
      t.string :favoritable_type, null: false, limit: 20
      t.bigint :favoritable_id, null: false
      t.datetime :created_at, null: false
    end
    add_index :favorites, [ :user_id, :favoritable_type, :favoritable_id ], unique: true
    # Mis favoritos de un tipo, más recientes primero (paginado por id).
    add_index :favorites, [ :user_id, :favoritable_type, :id ], order: { id: :desc }
    add_index :favorites, [ :favoritable_type, :favoritable_id ]
  end
end
