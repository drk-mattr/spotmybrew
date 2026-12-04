# Formato JSON de las respuestas del API. Un solo lugar para web, iOS y Android.
module ApiJson
  extend self

  # Los conteos, `following`, `follows_you` y `blocked` se pueden pasar ya calculados (listas) para no
  # consultar por fila. Los tres flags solo van cuando hay sesión (viewer) y no es uno mismo.
  def user(user, viewer: nil, following: nil, follows_you: nil, blocked: nil, following_count: nil, followers_count: nil)
    flags = viewer && viewer != user
    following = viewer.following?(user) if following.nil? && flags
    follows_you = user.following?(viewer) if follows_you.nil? && flags
    blocked = viewer.blocking?(user) if blocked.nil? && flags
    {
      id: user.id,
      username: user.username,
      display_name: user.display_name,
      avatar_url: attachment_url(user.avatar, :thumb),
      checkins_count: user.checkins_count,
      cafes_count: user.cafes_count,
      following_count: following_count || user.active_follows.size,
      followers_count: followers_count || user.passive_follows.size,
      following: following,
      follows_you: follows_you,
      blocked: blocked
    }.compact
  end

  # Lista de usuarios (búsqueda, seguidores, likes) con conteos y flags en pocas consultas para toda la
  # página, no por fila. Quien llama precarga `avatar_attachment: :blob`.
  def users(users, viewer: nil)
    ids = users.map(&:id)
    return [] if ids.empty?

    following_counts = Follow.where(follower_id: ids).group(:follower_id).count
    followers_counts = Follow.where(followed_id: ids).group(:followed_id).count
    if viewer
      following = viewer.active_follows.where(followed_id: ids).pluck(:followed_id).to_set
      follows_you = viewer.passive_follows.where(follower_id: ids).pluck(:follower_id).to_set
      blocked = viewer.active_blocks.where(blocked_id: ids).pluck(:blocked_id).to_set
    end

    users.map do |user|
      flags = viewer && viewer.id != user.id
      self.user(user,
        following: flags ? following.include?(user.id) : nil,
        follows_you: flags ? follows_you.include?(user.id) : nil,
        blocked: flags ? blocked.include?(user.id) : nil,
        following_count: following_counts.fetch(user.id, 0),
        followers_count: followers_counts.fetch(user.id, 0))
    end
  end

  def me(user)
    self.user(user).merge(email: user.email, needs_username: user.username.nil?, admin: user.admin?,
      superadmin: user.superadmin?, locale: Locales.normalize(user.locale) || I18n.locale.to_s,
      comments_enabled: user.comments_enabled, unread_notifications: user.notifications.visible_to(user).unread.count)
  end

  # GET/PATCH /v1/me/settings
  def settings(user)
    { locale: Locales.normalize(user.locale) || I18n.locale.to_s, comments_enabled: user.comments_enabled, push: user.push_preferences }
  end

  # `actor.following` = si quien recibe el aviso ya sigue al actor (para "Seguir también").
  # `follows` trae lo precalculado por la lista: {following: Set, following_counts:, followers_counts:}.
  def notification(notification, follows:)
    actor = notification.actor
    {
      id: notification.id,
      kind: notification.kind,
      created_at: notification.created_at.iso8601,
      read: notification.read?,
      actor: user(actor,
        following: follows[:following].include?(actor.id),
        following_count: follows[:following_counts].fetch(actor.id, 0),
        followers_count: follows[:followers_counts].fetch(actor.id, 0)),
      subject: notification_subject(notification)
    }
  end

  # like, repost, friend_post → la calificación: { type: "checkin", id, cafe, drink, rating, photo_url }.
  # comment → la calificación + `comment: { id, body }`. follow → nil.
  # claim → el lugar reclamado: { type: "cafe", id, name, kind, status }.
  # El controlador precarga cafe y foto de los check-ins de la página.
  def notification_subject(notification)
    subject = notification.subject
    if notification.kind == "claim" && subject.is_a?(CafeClaim)
      return { type: "cafe", id: subject.cafe.id, name: subject.cafe.name, kind: subject.cafe.kind, status: subject.status }
    end
    if notification.kind == "comment" && subject.is_a?(Comment)
      return checkin_subject(subject.checkin).merge(comment: { id: subject.id, body: subject.body })
    end
    return unless notification.kind.in?(%w[like repost friend_post]) && subject.is_a?(Checkin)

    checkin_subject(subject)
  end

  def checkin_subject(subject)
    {
      type: "checkin",
      id: subject.id,
      cafe: { id: subject.cafe.id, name: subject.cafe.name, kind: subject.cafe.kind },
      drink: subject.drink,
      rating: subject.rating.to_f,
      photo_url: attachment_url(subject.photo, :display)
    }
  end

  # rank y photo (attachment) los calcula quien llama para evitar consultas por fila.
  def cafe(cafe, lat: nil, lng: nil, rank: nil, photo: nil)
    {
      id: cafe.id,
      kind: cafe.kind,
      place_id: cafe.google_place_id,
      name: cafe.name,
      address: cafe.address,
      lat: cafe.lat.to_f,
      lng: cafe.lng.to_f,
      city: cafe.city,
      city_name: cafe.city_name,
      country_code: cafe.country_code,
      rating_avg: cafe.rating_avg&.to_f,
      checkins_count: cafe.checkins_count,
      score: cafe.score&.to_f,
      distance_m: lat && lng ? cafe.distance_to(lat, lng) : nil,
      rank: rank,
      photo_url: photo && attachment_url(photo, :display),
      description: cafe.description,
      website: cafe.website,
      instagram: cafe.instagram,
      phone: cafe.phone,
      claimed: cafe.owner_id.present?,
      owner: cafe_owner(cafe)
    }.tap { with_favorited(_1, "Cafe", cafe.id) }.tap { with_claim(_1, cafe) }
  end

  # Versión ligera para el mapa público: solo lo que pinta el pin, la lista y la tarjeta.
  def map_cafe(cafe, rank:, photo: nil)
    {
      id: cafe.id,
      kind: cafe.kind,
      name: cafe.name,
      address: cafe.address,
      lat: cafe.lat.to_f,
      lng: cafe.lng.to_f,
      rating_avg: cafe.rating_avg&.to_f,
      checkins_count: cafe.checkins_count,
      rank: rank,
      photo_url: photo && attachment_url(photo, :display)
    }.tap { with_favorited(_1, "Cafe", cafe.id) }
  end

  # Resultado de Google combinado con lo que ya sabemos de esa cafetería.
  def place(place, cafe: nil, lat: nil, lng: nil)
    {
      id: cafe&.id,
      kind: cafe&.kind || place[:kind] || Cafe::DEFAULT_KIND,
      place_id: place[:place_id],
      name: cafe&.name || place[:name],
      address: place[:address],
      lat: place[:lat],
      lng: place[:lng],
      rating_avg: cafe&.rating_avg&.to_f,
      checkins_count: cafe&.checkins_count || 0,
      distance_m: lat && lng ? Geo.distance_m(lat, lng, place[:lat], place[:lng]) : nil
    }.tap { with_favorited(_1, "Cafe", cafe.id) if cafe }
  end

  # `liked_ids` / `reposted_ids` (Set) solo con sesión: los precalcula quien llama con Checkin.viewer_flags
  # para toda la página. `comments_enabled` es la configuración del autor.
  def checkin(checkin, liked_ids: nil, reposted_ids: nil)
    {
      id: checkin.id,
      rating: checkin.rating.to_f,
      drink: checkin.drink,
      drink_id: checkin.drink_id,
      note: checkin.note,
      photo_url: attachment_url(checkin.photo, :display),
      created_at: checkin.created_at.iso8601,
      user: user_summary(checkin.user),
      cafe: { id: checkin.cafe.id, kind: checkin.cafe.kind, name: checkin.cafe.name, rating_avg: checkin.cafe.rating_avg&.to_f },
      likes_count: checkin.likes_count,
      comments_count: checkin.comments_count,
      comments_enabled: checkin.user.comments_enabled,
      reposts_count: checkin.reposts_count,
      by_owner: checkin.cafe.owner_id.present? && checkin.cafe.owner_id == checkin.user_id
    }.tap do |json|
      json[:liked] = liked_ids.include?(checkin.id) if liked_ids
      json[:reposted] = reposted_ids.include?(checkin.id) if reposted_ids
    end
  end

  # `user` corto (como el de un check-in) para listas largas: comentarios, `reposted_by`.
  def user_summary(user)
    { id: user.id, username: user.username, display_name: user.display_name, avatar_url: attachment_url(user.avatar, :thumb) }
  end

  # `can_delete` solo con sesión (`viewer`): autor del comentario, autor del check-in o admin.
  def comment(comment, viewer: nil)
    {
      id: comment.id,
      body: comment.body,
      created_at: comment.created_at.iso8601,
      user: user_summary(comment.user)
    }.tap { _1[:can_delete] = comment.deletable_by?(viewer) if viewer }
  end

  def drink(drink)
    {
      id: drink.id,
      name: drink.name,
      category: drink.category,
      rating_avg: drink.rating_avg&.to_f,
      checkins_count: drink.checkins_count
    }.tap { with_favorited(_1, "Drink", drink.id) }
  end

  # Reclamo de un lugar. `admin: true` agrega quién lo pidió (con email).
  def claim(claim, admin: false)
    cafe = claim.cafe
    {
      id: claim.id,
      status: claim.status,
      role: claim.role,
      contact_phone: claim.contact_phone,
      message: claim.message,
      created_at: claim.created_at.iso8601,
      reviewed_at: claim.reviewed_at&.iso8601,
      reject_reason: claim.reject_reason,
      cafe: { id: cafe.id, name: cafe.name, kind: cafe.kind, address: cafe.address, city_name: cafe.city_name }
    }.tap { _1[:user] = admin_user(claim.user) if admin }
  end

  # Usuario visto por un admin: el `user` público más email, admin, banned_at y created_at.
  def admin_user(user, **counts)
    self.user(user, **counts).merge(email: user.email, admin: user.admin?,
      banned_at: user.banned_at&.iso8601, created_at: user.created_at.iso8601)
  end

  def page(records, &block)
    items = records.map(&block)
    { items: items, next_before: records.size == ApplicationController::PAGE_SIZE ? records.last.id : nil }
  end

  private
    # Dueño del lugar (null si no tiene o si está suspendido).
    def cafe_owner(cafe)
      owner = cafe.owner_id && cafe.owner
      owner && !owner.banned? ? user(owner) : nil
    end

    # Con sesión, `my_claim` (status del último reclamo o null) y `can_edit` (dueño o admin).
    def with_claim(hash, cafe)
      statuses = Current.claim_statuses
      return unless statuses

      hash[:my_claim] = statuses[cafe.id]
      hash[:can_edit] = cafe.editable_by?(Current.user)
    end

    # Con sesión, `favorited` (bool) en cada lugar y bebida; los ids salen de Current (una consulta por request).
    def with_favorited(hash, type, id)
      ids = Current.favorite_ids(type)
      hash[:favorited] = ids.include?(id) if ids
    end

    def attachment_url(attachment, variant)
      return unless attachment.attached?

      Rails.application.routes.url_helpers.rails_representation_url(attachment.variant(variant))
    end
end
