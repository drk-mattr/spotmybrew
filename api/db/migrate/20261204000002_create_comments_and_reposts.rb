# Comentarios y reposts en calificaciones (v6). Los contadores de checkins se recalculan en los modelos.
class CreateCommentsAndReposts < ActiveRecord::Migration[8.0]
  def change
    create_table :comments do |t|
      t.references :checkin, null: false, index: false, foreign_key: { on_delete: :cascade }
      t.references :user, null: false, foreign_key: { on_delete: :cascade }
      t.string :body, limit: 500, null: false
      t.timestamps
    end
    # Página de comentarios de un check-in por id; y series por día del superadmin.
    add_index :comments, [ :checkin_id, :id ]
    add_index :comments, :created_at

    create_table :reposts do |t|
      t.references :user, null: false, index: false, foreign_key: { on_delete: :cascade }
      t.references :checkin, null: false, foreign_key: { on_delete: :cascade }
      t.datetime :created_at, null: false
    end
    add_index :reposts, [ :user_id, :checkin_id ], unique: true
    # Reposts de un usuario por fecha (perfil y feed "Para ti").
    add_index :reposts, [ :user_id, :created_at ]
    add_index :reposts, :created_at

    add_column :checkins, :comments_count, :integer, default: 0, null: false
    add_column :checkins, :reposts_count, :integer, default: 0, null: false
  end
end
