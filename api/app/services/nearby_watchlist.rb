# Lista de lugares para los avisos de cercanía de iOS (contrato v9). El teléfono monitorea estas regiones y
# decide solo cuándo avisar; aquí solo se arma la lista. La ubicación que llega no se guarda.
#
# Razones en orden de peso (cada lugar sale una vez, con la de más peso):
# favorite (tus favoritos a ≤ 10 km) > friend (alguien que sigues calificó ahí en 14 días, a ≤ 10 km) >
# top (rating ≥ 4.3 con ≥ 3 calificaciones a ≤ 5 km que tú no has calificado). Dentro de cada razón, el más
# cercano primero. Fuera: bloqueos en ambos sentidos y suspendidos (los lugares borrados ya no existen).
class NearbyWatchlist
  REASONS = %w[favorite friend top].freeze
  MAX_PLACES = 19
  REFRESH_RADIUS_M = 3000
  REGION_RADIUS_M = 150
  FAVORITE_M = 10_000
  FRIEND_M = 10_000
  FRIEND_WINDOW = 14.days
  TOP_M = 5000
  TOP_MIN_RATING = 4.3
  TOP_MIN_COUNT = 3

  def initialize(user, lat:, lng:)
    @user = user
    @lat = lat
    @lng = lng
  end

  def as_json(*)
    { refresh_radius_m: REFRESH_RADIUS_M, places: places }
  end

  private
    def places
      seen = Set.new
      REASONS.flat_map { send(_1) }.select { seen.add?(_1[:cafe].id) }.first(MAX_PLACES).map do |entry|
        { cafe: cafe_json(entry[:cafe]), reason: entry[:reason], friend: entry[:friend] && ApiJson.user_summary(entry[:friend]),
          friend_checkin_at: entry[:at]&.iso8601, radius_m: REGION_RADIUS_M }
      end
    end

    # [{ cafe:, reason: }] a ≤ radius del scope, el más cercano primero.
    def closest(scope, radius)
      scope.near(@lat, @lng, radius).to_a.filter_map { |cafe| [ cafe, cafe.distance_to(@lat, @lng) ] if cafe.distance_to(@lat, @lng) <= radius }
        .sort_by { |cafe, distance| [ distance, cafe.id ] }.map(&:first)
    end

    def favorite
      cafes = Cafe.where(id: @user.favorites.where(favoritable_type: "Cafe").select(:favoritable_id))
      closest(cafes, FAVORITE_M).map { { cafe: _1, reason: "favorite" } }
    end

    # Por lugar, la calificación más reciente de alguien que sigues (visible en los dos sentidos, no suspendido).
    def friend
      followed = Follow.where(follower_id: @user.id).select(:followed_id)
      recent = Checkin.where(user_id: followed).where(user_id: User.without_blocks_with(@user).select(:id))
        .where(created_at: FRIEND_WINDOW.ago..)
      cafes = closest(Cafe.where(id: recent.select(:cafe_id)), FRIEND_M)
      return [] if cafes.empty?

      latest = recent.where(cafe_id: cafes.map(&:id)).select("DISTINCT ON (checkins.cafe_id) checkins.*")
        .order(:cafe_id, created_at: :desc, id: :desc).includes(user: { avatar_attachment: :blob }).index_by(&:cafe_id)
      cafes.filter_map do |cafe|
        checkin = latest[cafe.id]
        { cafe: cafe, reason: "friend", friend: checkin.user, at: checkin.created_at } if checkin
      end
    end

    def top
      cafes = Cafe.where(rating_avg: TOP_MIN_RATING.., checkins_count: TOP_MIN_COUNT..)
        .where.not(id: Checkin.where(user_id: @user.id).select(:cafe_id))
      closest(cafes, TOP_M).map { { cafe: _1, reason: "top" } }
    end

    def cafe_json(cafe)
      { id: cafe.id, name: cafe.name, kind: cafe.kind, lat: cafe.lat.to_f, lng: cafe.lng.to_f,
        rating: cafe.rating_avg&.to_f, city_name: cafe.city_name }
    end
end
