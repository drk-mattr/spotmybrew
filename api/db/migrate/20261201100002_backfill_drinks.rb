# Crea las bebidas a partir del texto `drink` de los check-ins que ya existen y les liga el drink_id.
# Autocontenida (no usa los modelos de la app) para que siga corriendo aunque los modelos cambien.
class BackfillDrinks < ActiveRecord::Migration[8.0]
  class MigrationDrink < ActiveRecord::Base
    self.table_name = "drinks"
  end

  class MigrationCheckin < ActiveRecord::Base
    self.table_name = "checkins"
  end

  def up
    rows = MigrationCheckin.joins("JOIN cafes ON cafes.id = checkins.cafe_id")
      .where(drink_id: nil).where.not(drink: [ nil, "" ]).order(:id)
      .pluck("checkins.id", "checkins.cafe_id", "checkins.user_id", "checkins.drink", "cafes.kind")

    rows.each do |checkin_id, cafe_id, user_id, raw, kind|
      name = raw.squish
      next unless name.length.between?(2, 60)

      normalized = I18n.transliterate(name).downcase.squish
      drink = MigrationDrink.find_or_create_by!(cafe_id: cafe_id, normalized_name: normalized) do |d|
        d.name = name
        d.category = kind
        d.created_by_id = user_id
      end
      MigrationCheckin.where(id: checkin_id).update_all(drink_id: drink.id)
    end

    execute <<~SQL
      UPDATE drinks SET checkins_count = s.n, rating_avg = round(s.avg, 2)
      FROM (SELECT drink_id, count(*) AS n, avg(rating) AS avg FROM checkins WHERE drink_id IS NOT NULL GROUP BY drink_id) s
      WHERE drinks.id = s.drink_id
    SQL
  end

  def down
    MigrationCheckin.update_all(drink_id: nil)
    MigrationDrink.delete_all
  end
end
