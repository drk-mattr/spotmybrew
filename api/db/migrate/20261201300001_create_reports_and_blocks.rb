# Seguridad del contenido (Apple 1.2): reportes de check-ins y usuarios, y bloqueos entre usuarios.
class CreateReportsAndBlocks < ActiveRecord::Migration[8.0]
  def change
    create_table :reports do |t|
      t.references :reporter, null: false, foreign_key: { to_table: :users, on_delete: :cascade }
      t.references :target, polymorphic: true, null: false
      t.string :reason, null: false, limit: 20
      t.string :details, limit: 500
      t.datetime :reviewed_at
      t.timestamps
    end
    add_index :reports, [ :reporter_id, :target_type, :target_id ], unique: true

    create_table :blocks do |t|
      t.references :blocker, null: false, index: false, foreign_key: { to_table: :users, on_delete: :cascade }
      t.references :blocked, null: false, foreign_key: { to_table: :users, on_delete: :cascade }
      t.timestamps
    end
    add_index :blocks, [ :blocker_id, :blocked_id ], unique: true
    add_check_constraint :blocks, "blocker_id <> blocked_id", name: "blocks_not_self"
  end
end
