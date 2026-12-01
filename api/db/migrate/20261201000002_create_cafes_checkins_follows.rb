class CreateCafesCheckinsFollows < ActiveRecord::Migration[8.0]
  def change
    create_table :cafes do |t|
      t.string :google_place_id
      t.string :name, null: false, limit: 120
      t.string :address
      t.decimal :lat, precision: 10, scale: 7, null: false
      t.decimal :lng, precision: 10, scale: 7, null: false
      t.string :city, null: false
      t.integer :checkins_count, null: false, default: 0
      t.decimal :ratings_sum, precision: 10, scale: 1, null: false, default: 0
      t.decimal :rating_avg, precision: 3, scale: 2
      t.decimal :score, precision: 4, scale: 3
      t.datetime :last_checkin_at
      t.references :created_by, foreign_key: { to_table: :users, on_delete: :nullify }
      t.timestamps
    end
    add_index :cafes, :google_place_id, unique: true, where: "google_place_id IS NOT NULL"
    add_index :cafes, [ :city, :score ], order: { score: "DESC NULLS LAST" }
    add_index :cafes, [ :lat, :lng ]

    create_table :checkins do |t|
      t.references :user, null: false, foreign_key: { on_delete: :cascade }
      t.references :cafe, null: false, foreign_key: { on_delete: :cascade }
      t.decimal :rating, precision: 2, scale: 1, null: false
      t.string :drink, limit: 60
      t.string :note, limit: 500
      t.timestamps
    end
    add_index :checkins, [ :cafe_id, :created_at ], order: { created_at: :desc }
    add_index :checkins, [ :user_id, :created_at ], order: { created_at: :desc }
    add_check_constraint :checkins, "rating BETWEEN 0.5 AND 5 AND rating * 2 = floor(rating * 2)", name: "checkins_rating_half_steps"

    create_table :follows do |t|
      t.references :follower, null: false, foreign_key: { to_table: :users, on_delete: :cascade }
      t.references :followed, null: false, foreign_key: { to_table: :users, on_delete: :cascade }
      t.timestamps
    end
    add_index :follows, [ :follower_id, :followed_id ], unique: true
    add_check_constraint :follows, "follower_id <> followed_id", name: "follows_not_self"
  end
end
