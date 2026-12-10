# URLs públicas sin ids de la base: /cafeterias/<slug> y ?checkin=<public_id> (token opaco).
class AddSlugsAndPublicIds < ActiveRecord::Migration[8.0]
  class MigrationCafe < ApplicationRecord
    self.table_name = "cafes"
  end

  class MigrationCheckin < ApplicationRecord
    self.table_name = "checkins"
  end

  def up
    add_column :cafes, :slug, :string, limit: 100
    add_column :checkins, :public_id, :string, limit: 16

    taken = Set.new
    MigrationCafe.order(:id).find_each do |cafe|
      base = Cafe.slug_base(cafe.name, cafe.city_name)
      slug = base
      n = 1
      slug = "#{base}-#{n += 1}" while taken.include?(slug)
      taken << slug
      cafe.update_columns(slug: slug)
    end
    MigrationCheckin.where(public_id: nil).find_each do |checkin|
      checkin.update_columns(public_id: Checkin.generate_public_id)
    end

    change_column_null :cafes, :slug, false
    change_column_null :checkins, :public_id, false
    add_index :cafes, :slug, unique: true
    add_index :checkins, :public_id, unique: true
  end

  def down
    remove_column :cafes, :slug
    remove_column :checkins, :public_id
  end
end
