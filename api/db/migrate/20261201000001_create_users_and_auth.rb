class CreateUsersAndAuth < ActiveRecord::Migration[8.0]
  def change
    enable_extension "citext"

    create_table :users do |t|
      t.citext :email, null: false
      t.citext :username
      t.string :display_name, limit: 60
      t.integer :checkins_count, null: false, default: 0
      t.integer :cafes_count, null: false, default: 0
      t.timestamps
    end
    add_index :users, :email, unique: true
    add_index :users, :username, unique: true
    add_check_constraint :users, "username IS NULL OR username ~ '^[a-z0-9_]{3,20}$'", name: "users_username_format"

    create_table :login_codes do |t|
      t.citext :email, null: false
      t.string :code_digest, null: false
      t.datetime :expires_at, null: false
      t.integer :attempts, null: false, default: 0
      t.datetime :consumed_at
      t.timestamps
    end
    add_index :login_codes, [ :email, :created_at ]

    create_table :sessions do |t|
      t.references :user, null: false, foreign_key: { on_delete: :cascade }
      t.string :token_digest, null: false
      t.string :device_name
      t.datetime :last_used_at
      t.timestamps
    end
    add_index :sessions, :token_digest, unique: true
  end
end
