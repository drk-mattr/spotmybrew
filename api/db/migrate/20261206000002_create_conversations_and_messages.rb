# Chat (v7): conversaciones directas y de grupo, sus miembros (bandeja/desconocidos, leído, silencio) y mensajes.
class CreateConversationsAndMessages < ActiveRecord::Migration[8.0]
  def change
    create_table :conversations do |t|
      t.string :kind, null: false, limit: 10
      t.string :title, limit: 60
      # "<id menor>:<id mayor>" en directs: a lo más una conversación por par de usuarios.
      t.string :direct_key, limit: 50
      t.references :created_by, foreign_key: { to_table: :users, on_delete: :nullify }
      t.datetime :last_message_at
      t.timestamps
    end
    add_index :conversations, :direct_key, unique: true
    add_index :conversations, :created_at

    create_table :conversation_members do |t|
      t.references :conversation, null: false, index: false, foreign_key: { on_delete: :cascade }
      t.references :user, null: false, index: false, foreign_key: { on_delete: :cascade }
      t.string :role, null: false, default: "member", limit: 10
      t.string :folder, null: false, default: "inbox", limit: 10
      t.bigint :last_read_message_id
      t.datetime :muted_until
      t.datetime :joined_at, null: false
      t.datetime :left_at
      # Push de desconocidos: uno por conversación hasta que contestes.
      t.datetime :stranger_push_at
      # Best effort: la app avisa por el canal que está viendo esta conversación (no se manda push).
      t.datetime :viewing_at
      t.timestamps
    end
    add_index :conversation_members, %i[conversation_id user_id], unique: true
    add_index :conversation_members, %i[user_id folder]

    create_table :messages do |t|
      t.references :conversation, null: false, index: false, foreign_key: { on_delete: :cascade }
      # null = cuenta borrada ("Usuario eliminado").
      t.references :user, index: false, foreign_key: { on_delete: :nullify }
      t.string :kind, null: false, limit: 12
      t.text :body
      t.integer :duration_ms
      t.references :checkin, index: false, foreign_key: { on_delete: :nullify }
      t.bigint :story_id
      # Mensajes de sistema: qué pasó (created/added/removed/left/renamed/avatar) y a quién.
      t.string :system_event, limit: 20
      t.references :target_user, index: false, foreign_key: { to_table: :users, on_delete: :nullify }
      t.datetime :deleted_at
      t.timestamps
    end
    add_index :messages, %i[conversation_id id]
    add_index :messages, :user_id
    add_index :messages, :created_at
    add_index :messages, :checkin_id, where: "checkin_id IS NOT NULL"
  end
end
