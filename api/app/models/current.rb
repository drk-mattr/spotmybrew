class Current < ActiveSupport::CurrentAttributes
  attribute :session, :favorite_keys, :claim_keys
  delegate :user, to: :session, allow_nil: true

  # Ids (Set) de los favoritos de tipo `type` ("Cafe" | "Drink") del usuario de la sesión. Una sola
  # consulta por request para todo lo que se serialice; nil sin sesión.
  def favorite_ids(type)
    return unless user

    self.favorite_keys ||= user.favorites.pluck(:favoritable_type, :favoritable_id)
      .group_by(&:first).transform_values { |rows| rows.map(&:last).to_set }
    favorite_keys.fetch(type, Set.new)
  end

  # { cafe_id => status } del reclamo más reciente del usuario de la sesión en cada lugar. Una sola
  # consulta por request; nil sin sesión.
  def claim_statuses
    return unless user

    self.claim_keys ||= user.cafe_claims.order(:id).pluck(:cafe_id, :status).to_h
  end
end
