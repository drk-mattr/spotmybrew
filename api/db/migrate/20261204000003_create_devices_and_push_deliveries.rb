# Dispositivos para push (APNs / FCM) y bitácora de envíos para el superadmin (v6).
class CreateDevicesAndPushDeliveries < ActiveRecord::Migration[8.0]
  def change
    create_table :devices do |t|
      t.references :user, null: false, foreign_key: { on_delete: :cascade }
      t.string :token, null: false, limit: 512
      t.string :platform, null: false, limit: 10
      t.string :environment, limit: 12
      t.string :app_version, limit: 30
      t.string :locale, limit: 10
      t.timestamps
    end
    add_index :devices, :token, unique: true

    create_table :push_deliveries do |t|
      t.references :notification, foreign_key: { on_delete: :nullify }
      t.references :device, foreign_key: { on_delete: :nullify }
      t.references :user, foreign_key: { on_delete: :nullify }
      t.string :platform, limit: 10
      t.string :status, null: false, limit: 10
      t.string :error, limit: 500
      t.datetime :created_at, null: false
    end
    add_index :push_deliveries, :created_at
  end
end
