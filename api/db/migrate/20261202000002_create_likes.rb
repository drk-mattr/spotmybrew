# Likes en calificaciones (check-ins). `checkins.likes_count` es un contador que se recalcula en el modelo.
class CreateLikes < ActiveRecord::Migration[8.0]
  def change
    create_table :likes do |t|
      t.references :user, null: false, foreign_key: { on_delete: :cascade }
      t.references :checkin, null: false, index: false, foreign_key: { on_delete: :cascade }
      t.timestamps
    end
    # Único por (check-in, usuario); también sirve para listar los likes de un check-in por id.
    add_index :likes, [ :checkin_id, :user_id ], unique: true
    add_index :likes, [ :checkin_id, :id ], order: { id: :desc }

    # Los check-ins existentes quedan en 0 (el default rellena las filas).
    add_column :checkins, :likes_count, :integer, default: 0, null: false
  end
end
