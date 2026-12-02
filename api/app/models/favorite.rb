# Favorito privado de un usuario: un lugar o una bebida de un lugar. Solo lo ve su dueño.
class Favorite < ApplicationRecord
  TYPES = { "cafe" => "Cafe", "drink" => "Drink" }.freeze

  belongs_to :user
  belongs_to :favoritable, polymorphic: true

  validates :favoritable_type, inclusion: { in: TYPES.values }
  validates :favoritable_id, uniqueness: { scope: %i[user_id favoritable_type] }
end
