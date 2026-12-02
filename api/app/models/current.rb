class Current < ActiveSupport::CurrentAttributes
  attribute :session, :favorite_keys
  delegate :user, to: :session, allow_nil: true

  # Ids (Set) de los favoritos de tipo `type` ("Cafe" | "Drink") del usuario de la sesión. Una sola
  # consulta por request para todo lo que se serialice; nil sin sesión.
  def favorite_ids(type)
    return unless user

    self.favorite_keys ||= user.favorites.pluck(:favoritable_type, :favoritable_id)
      .group_by(&:first).transform_values { |rows| rows.map(&:last).to_set }
    favorite_keys.fetch(type, Set.new)
  end
end
