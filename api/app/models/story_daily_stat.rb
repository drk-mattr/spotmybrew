# Totales por día (zona de la app) de stories publicadas y vistas, para las métricas del superadmin: aunque
# las stories ya no se borran al expirar, su autor o un admin las pueden borrar; estos números se quedan.
class StoryDailyStat < ApplicationRecord
  COLUMNS = %w[stories views].freeze

  def self.bump!(column)
    column = column.to_s
    raise ArgumentError, column unless column.in?(COLUMNS)

    sql = sanitize_sql_array([ <<~SQL, Time.current.to_date ])
      INSERT INTO story_daily_stats (day, #{column}) VALUES (?, 1)
      ON CONFLICT (day) DO UPDATE SET #{column} = story_daily_stats.#{column} + 1
    SQL
    connection.execute(sql)
  end
end
