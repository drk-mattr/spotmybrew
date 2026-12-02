# Notificaciones dentro de la app. `kind` dice qué pasó ("follow" por ahora; luego p. ej.
# "checkin_at_your_place") y `subject` apunta a lo que la originó cuando hace falta (nil en follow).
class CreateNotifications < ActiveRecord::Migration[8.0]
  def change
    create_table :notifications do |t|
      t.references :recipient, null: false, index: false, foreign_key: { to_table: :users, on_delete: :cascade }
      t.references :actor, null: false, foreign_key: { to_table: :users, on_delete: :cascade }
      t.string :kind, null: false, limit: 40
      t.references :subject, polymorphic: true, index: false
      t.datetime :read_at
      t.timestamps
    end
    # La lista pagina por id; el contador y "no leídas" usan read_at.
    add_index :notifications, [ :recipient_id, :id ], order: { id: :desc }
    add_index :notifications, [ :recipient_id, :read_at, :created_at ], order: { created_at: :desc }
  end
end
