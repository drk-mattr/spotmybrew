# Moderación: admins (users.admin), usuarios suspendidos (users.banned_at) y bitácora de acciones de admin.
class AddAdminAndBans < ActiveRecord::Migration[8.0]
  def change
    add_column :users, :admin, :boolean, default: false, null: false
    add_column :users, :banned_at, :datetime
    add_index :users, :banned_at, where: "banned_at IS NOT NULL"

    create_table :admin_actions do |t|
      t.references :admin, foreign_key: { to_table: :users, on_delete: :nullify }
      t.string :action, null: false, limit: 40
      t.string :target_type, limit: 20
      t.bigint :target_id
      t.jsonb :details, null: false, default: {}
      t.datetime :created_at, null: false
    end
    add_index :admin_actions, [ :target_type, :target_id ]
  end
end
