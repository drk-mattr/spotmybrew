# Visitantes del día de un link, solo para contar únicos: un hash de (link, IP, navegador) con una llave que
# cambia cada día, así que no sirve para seguir a nadie de un día a otro. Se borran al pasar el día.
class ShortLinkVisitor < ApplicationRecord
  belongs_to :short_link

  def self.purge_old!
    where(day: ...Time.current.to_date).delete_all
  end
end
