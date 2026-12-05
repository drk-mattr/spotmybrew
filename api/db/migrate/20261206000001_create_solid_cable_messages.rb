# Mensajes de Action Cable (Solid Cable) en el mismo Postgres: sin Redis. Se purgan solos (message_retention).
class CreateSolidCableMessages < ActiveRecord::Migration[8.0]
  def change
    create_table :solid_cable_messages, if_not_exists: true do |t|
      t.binary :channel, limit: 1024, null: false
      t.binary :payload, limit: 536_870_912, null: false
      t.datetime :created_at, null: false
      t.bigint :channel_hash, null: false
      t.index :channel
      t.index :channel_hash
      t.index :created_at
    end
  end
end
