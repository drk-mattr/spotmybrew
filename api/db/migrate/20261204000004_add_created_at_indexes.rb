# Índices por fecha para las series por día y "activos" del superadmin. Concurrentes: no bloquean escrituras.
class AddCreatedAtIndexes < ActiveRecord::Migration[8.0]
  disable_ddl_transaction!

  def change
    add_index :users, :created_at, algorithm: :concurrently, if_not_exists: true
    add_index :checkins, :created_at, algorithm: :concurrently, if_not_exists: true
    add_index :likes, :created_at, algorithm: :concurrently, if_not_exists: true
    add_index :cafes, :created_at, algorithm: :concurrently, if_not_exists: true
    add_index :follows, :created_at, algorithm: :concurrently, if_not_exists: true
    add_index :sessions, :last_used_at, algorithm: :concurrently, if_not_exists: true
    add_index :admin_actions, :created_at, algorithm: :concurrently, if_not_exists: true
  end
end
