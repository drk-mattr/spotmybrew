# Cuenta privada y solicitudes de seguimiento (v10).
class AddPrivateAndFollowRequests < ActiveRecord::Migration[8.0]
  def change
    add_column :users, :private, :boolean, null: false, default: false

    create_table :follow_requests do |t|
      t.references :requester, null: false, foreign_key: { to_table: :users, on_delete: :cascade }
      t.references :target, null: false, foreign_key: { to_table: :users, on_delete: :cascade }, index: false
      t.timestamps
    end
    add_index :follow_requests, %i[target_id id]
    add_index :follow_requests, %i[requester_id target_id], unique: true
  end
end
