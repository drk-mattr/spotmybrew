# Sugerencias de gente a seguir (v8). Consultas SQL directas, sin jobs. Razones en orden de peso:
# friends_of_friends (la siguen personas que sigues) > same_places (calificó donde tú calificaste) >
# nearby (calificó a ≤ 50 km en los últimos 60 días) > popular (relleno: seguidores + actividad reciente).
# Fuera: tú, a quien ya sigues, bloqueos en cualquier dirección, suspendidos, sin username y descartados (90 días).
#
# La lista ordenada se cachea 10 min por usuario/zona; al leerla se vuelve a filtrar contra lo de ahora (seguir,
# descartar o bloquear la saca al instante, sin invalidar nada).
class Suggestions
  REASONS = %w[friends_of_friends same_places nearby popular].freeze
  NEARBY_M = 50_000
  NEARBY_WINDOW = 60.days
  POPULAR_WINDOW = 30.days
  MUTUALS_SHOWN = 2
  CACHE_TTL = 10.minutes
  # Se cachean de más para rellenar cuando sigues o descartas a alguien de la lista.
  SLACK = 10

  def initialize(user, limit:, lat: nil, lng: nil)
    @user = user
    @limit = limit
    @lat = lat
    @lng = lng
  end

  # [{ user, reason, mutuals_count, mutuals: [user corto] }]
  def items
    ranked = Rails.cache.fetch(cache_key, expires_in: CACHE_TTL) { rank(@limit + SLACK) }
    allowed = eligible.where(id: ranked.map(&:first)).pluck(:id).to_set
    ranked = ranked.select { allowed.include?(_1.first) }.first(@limit)
    return [] if ranked.empty?

    ids = ranked.map(&:first)
    users = User.where(id: ids).includes(avatar_attachment: :blob).index_by(&:id)
    json = ApiJson.users(ids.map { users[_1] }, viewer: @user).index_by { _1[:id] }
    mutual_rows = mutual_follows.where(followed_id: ids).order(id: :desc).pluck(:followed_id, :follower_id)
    mutual_ids = mutual_rows.group_by(&:first).transform_values { |rows| rows.map(&:last) }
    mutual_users = User.where(id: mutual_ids.values.flat_map { _1.first(MUTUALS_SHOWN) }).includes(avatar_attachment: :blob).index_by(&:id)

    ranked.map do |id, reason|
      mine = mutual_ids.fetch(id, [])
      { user: json[id], reason: reason, mutuals_count: mine.size,
        mutuals: mine.first(MUTUALS_SHOWN).filter_map { mutual_users[_1] }.map { ApiJson.user_summary(_1) } }
    end
  end

  private
    # [[user_id, reason]] en orden; cada persona con su razón de más peso.
    def rank(size)
      seen = Set.new
      REASONS.flat_map do |reason|
        next [] if seen.size >= size

        send(reason, size).filter_map { |id| [ id, reason ] if seen.add?(id) }
      end.first(size)
    end

    def eligible
      @eligible ||= User.without_blocks_with(@user).where.not(username: nil).where(username_generated: false).where.not(id: @user.id)
        .where.not(id: Follow.where(follower_id: @user.id).select(:followed_id))
        .where.not(id: SuggestionDismissal.active.where(user_id: @user.id).select(:dismissed_user_id))
    end

    # Follows de gente que sigues (visibles para ti) hacia otros: la base de friends_of_friends y mutuals.
    def mutual_follows
      Follow.where(follower_id: Follow.where(follower_id: @user.id).select(:followed_id))
        .where(follower_id: User.without_blocks_with(@user).select(:id))
    end

    def friends_of_friends(size)
      mutual_follows.where(followed_id: eligible.select(:id)).group(:followed_id)
        .order(Arel.sql("COUNT(*) DESC"), :followed_id).limit(size).pluck(:followed_id)
    end

    # Las cuentas privadas (v10) no salen por dónde calificaron (same_places, nearby): eso es su contenido.
    def same_places(size)
      Checkin.where(cafe_id: Checkin.where(user_id: @user.id).select(:cafe_id), user_id: eligible.where(private: false).select(:id))
        .group(:user_id).order(Arel.sql("COUNT(DISTINCT checkins.cafe_id) DESC, MAX(checkins.id) DESC")).limit(size).pluck(:user_id)
    end

    def nearby(size)
      lat, lng = center
      return [] unless lat

      Checkin.where(cafe_id: Cafe.near(lat, lng, NEARBY_M).select(:id), user_id: eligible.where(private: false).select(:id), created_at: NEARBY_WINDOW.ago..)
        .group(:user_id).order(Arel.sql("COUNT(*) DESC, MAX(checkins.id) DESC")).limit(size).pluck(:user_id)
    end

    def popular(size)
      score = User.sanitize_sql_array([ "(SELECT COUNT(*) FROM follows WHERE follows.followed_id = users.id) + " \
        "(SELECT COUNT(*) FROM checkins WHERE checkins.user_id = users.id AND checkins.created_at >= ?)", POPULAR_WINDOW.ago ])
      eligible.order(Arel.sql("#{score} DESC, users.checkins_count DESC, users.id DESC")).limit(size).pluck(:id)
    end

    # lat/lng del request; si no, el lugar de tu última calificación.
    def center
      return [ @lat, @lng ] if @lat

      cafe = Cafe.joins(:checkins).where(checkins: { user_id: @user.id }).order("checkins.id DESC").first
      cafe ? [ cafe.lat.to_f, cafe.lng.to_f ] : [ nil, nil ]
    end

    def cache_key
      zone = @lat ? "#{@lat.round(1)},#{@lng.round(1)}" : "-"
      "suggestions/v1/#{@user.id}/#{zone}/#{@limit}"
    end
end
