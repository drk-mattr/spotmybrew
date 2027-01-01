# Formato JSON de las respuestas del API. Un solo lugar para web, iOS y Android.
module ApiJson
  extend self

  # Los conteos, `following`, `follows_you`, `blocked` y `requested` se pueden pasar ya calculados (listas) para
  # no consultar por fila. Los flags solo van cuando hay sesión (viewer) y no es uno mismo. `private` siempre;
  # `follow_status` ("none" | "requested" | "following", v10) cuando se sabe `following`.
  def user(user, viewer: nil, following: nil, follows_you: nil, blocked: nil, requested: nil, following_count: nil, followers_count: nil)
    flags = viewer && viewer != user
    following = viewer.following?(user) if following.nil? && flags
    follows_you = user.following?(viewer) if follows_you.nil? && flags
    blocked = viewer.blocking?(user) if blocked.nil? && flags
    # Solo hay solicitudes hacia cuentas privadas (al volverse pública se aprueban todas).
    requested = user.private? && viewer.sent_follow_requests.exists?(target_id: user.id) if requested.nil? && flags && !following
    follow_status = following.nil? ? nil : follow_status(following, requested)
    {
      id: user.id,
      username: user.username,
      display_name: user.display_name,
      avatar_url: attachment_url(user.avatar, :thumb),
      avatar_full_url: attachment_url(user.avatar, :display),
      checkins_count: user.checkins_count,
      cafes_count: user.cafes_count,
      following_count: following_count || user.active_follows.size,
      followers_count: followers_count || user.passive_follows.size,
      private: user.private?,
      following: following,
      follow_status: follow_status,
      follows_you: follows_you,
      blocked: blocked
    }.compact
  end

  def follow_status(following, requested)
    return "following" if following

    requested ? "requested" : "none"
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
      private_ids = users.select(&:private?).map(&:id)
      requested = private_ids.any? ? viewer.sent_follow_requests.where(target_id: private_ids).pluck(:target_id).to_set : Set.new
    end

    users.map do |user|
      flags = viewer && viewer.id != user.id
      self.user(user,
        following: flags ? following.include?(user.id) : nil,
        follows_you: flags ? follows_you.include?(user.id) : nil,
        blocked: flags ? blocked.include?(user.id) : nil,
        requested: flags ? requested.include?(user.id) : nil,
        following_count: following_counts.fetch(user.id, 0),
        followers_count: followers_counts.fetch(user.id, 0))
    end
  end

  def me(user)
    self.user(user).merge(email: user.email, needs_username: user.needs_username?, admin: user.admin?,
      superadmin: user.superadmin?, locale: Locales.normalize(user.locale) || I18n.locale.to_s,
      comments_enabled: user.comments_enabled, unread_notifications: user.notifications.visible_to(user).unread.count,
      unread_messages: Chat.unread_folders(user)["inbox"], invite_url: user.invite_url, invited_count: user.invited_count,
      pending_follow_requests: user.received_follow_requests.where(requester_id: User.not_banned.select(:id)).count)
  end

  # GET/PATCH /v1/me/settings
  def settings(user)
    { locale: Locales.normalize(user.locale) || I18n.locale.to_s, comments_enabled: user.comments_enabled, push: user.push_preferences }
  end

  # `actor.following` = si quien recibe el aviso ya sigue al actor (para "Seguir también").
  # `follows` trae lo precalculado por la lista: {following: Set, requested: Set, following_counts:,
  # followers_counts:, request_ids: { actor_id => follow_request_id }}. `follow_request_id` solo en kind
  # `follow_request` (null si ya se resolvió).
  def notification(notification, follows:)
    actor = notification.actor
    {
      id: notification.id,
      kind: notification.kind,
      created_at: notification.created_at.iso8601,
      read: notification.read?,
      actor: user(actor,
        following: follows[:following].include?(actor.id),
        requested: follows.fetch(:requested, Set.new).include?(actor.id),
        following_count: follows[:following_counts].fetch(actor.id, 0),
        followers_count: follows[:followers_counts].fetch(actor.id, 0)),
      subject: notification_subject(notification)
    }.tap do |json|
      json[:follow_request_id] = follows.fetch(:request_ids, {})[actor.id] if notification.kind == "follow_request"
    end
  end

  # like, repost, friend_post → la calificación: { type: "checkin", id, cafe, drink, rating, photo_url }.
  # comment → la calificación + `comment: { id, body }`. follow → nil.
  # claim → el lugar reclamado: { type: "cafe", id, name, kind, status }.
  # El controlador precarga cafe y foto de los check-ins de la página.
  def notification_subject(notification)
    subject = notification.subject
    if notification.kind == "claim" && subject.is_a?(CafeClaim)
      return { type: "cafe", id: subject.cafe.id, slug: subject.cafe.slug, name: subject.cafe.name, kind: subject.cafe.kind, status: subject.status }
    end
    if notification.kind.in?(%w[comment mention]) && subject.is_a?(Comment)
      return with_mentioned_place(checkin_subject(subject.checkin).merge(comment: { id: subject.id, body: subject.body }), notification)
    end
    return unless notification.kind.in?(%w[like repost friend_post mention]) && subject.is_a?(Checkin)

    with_mentioned_place(checkin_subject(subject), notification)
  end

  # mention: `note` de la calificación y, si no mencionaron a quien recibe sino a un lugar suyo,
  # `mentioned_place: { slug, handle, name }` ("@ana mencionó a Cafe Imelda").
  def with_mentioned_place(json, notification)
    return json unless notification.kind == "mention"

    subject = notification.subject
    json[:note] = subject.note if subject.is_a?(Checkin)
    mentions = subject.mentions.includes(:mentionable).to_a
    unless mentions.any? { _1.mentionable_type == "User" && _1.mentionable_id == notification.recipient_id }
      place = mentions.map(&:mentionable).find { _1.is_a?(Cafe) && _1.owner_id == notification.recipient_id }
      json[:mentioned_place] = { slug: place.slug, handle: place.handle, name: place.name } if place
    end
    json
  end

  def checkin_subject(subject)
    {
      type: "checkin",
      id: subject.id,
      public_id: subject.public_id,
      cafe: { id: subject.cafe.id, slug: subject.cafe.slug, handle: subject.cafe.handle, name: subject.cafe.name, kind: subject.cafe.kind },
      drink: subject.drink,
      rating: subject.rating.to_f,
      photo_url: attachment_url(subject.photo, :display)
    }
  end

  # rank y photo (attachment) los calcula quien llama para evitar consultas por fila.
  def cafe(cafe, lat: nil, lng: nil, rank: nil, photo: nil)
    {
      id: cafe.id,
      slug: cafe.slug,
      handle: cafe.handle,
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
      slug: cafe.slug,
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
      slug: cafe&.slug,
      handle: cafe&.handle,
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
      public_id: checkin.public_id,
      rating: checkin.rating.to_f,
      drink: checkin.drink,
      drink_id: checkin.drink_id,
      note: checkin.note,
      mentions: mentions(checkin),
      photo_url: attachment_url(checkin.photo, :display),
      photos: checkin.photo_attachments.map { { id: _1.id.to_s, url: attachment_url(_1, :display) } },
      created_at: checkin.created_at.iso8601,
      edited_at: checkin.edited_at&.iso8601,
      user: user_summary(checkin.user),
      cafe: { id: checkin.cafe.id, slug: checkin.cafe.slug, handle: checkin.cafe.handle, kind: checkin.cafe.kind, name: checkin.cafe.name, rating_avg: checkin.cafe.rating_avg&.to_f },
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

  # Solo con sesión (`viewer`): `can_delete` (autor del comentario, autor del check-in o admin) y `can_edit`
  # (autor del comentario).
  def comment(comment, viewer: nil)
    {
      id: comment.id,
      body: comment.body,
      mentions: mentions(comment),
      created_at: comment.created_at.iso8601,
      edited_at: comment.edited_at&.iso8601,
      user: user_summary(comment.user)
    }.tap { _1.merge!(can_delete: comment.deletable_by?(viewer), can_edit: comment.editable_by?(viewer)) if viewer }
  end

  # @menciones de un texto para pintarlas como link: `handle` es como se escribió (sin la @) y el resto dice a
  # dónde lleva: persona → `username` actual (/u/<username>); lugar → `slug` (/cafeterias/<slug>; `id` solo para
  # abrir la pantalla dentro de las apps, nunca en URLs).
  def mentions(record)
    record.mentions.filter_map do |mention|
      target = mention.mentionable
      case target
      when User
        next if target.banned?

        { handle: mention.handle, type: "user", username: target.username, display_name: target.display_name }
      when Cafe then { handle: mention.handle, type: "cafe", id: target.id, slug: target.slug, name: target.name, kind: target.kind }
      end
    end
  end

  # Sugerencia del autocompletado al escribir "@…".
  def mention_suggestion(target)
    case target
    when User
      { type: "user", handle: target.username, username: target.username, display_name: target.display_name,
        avatar_url: attachment_url(target.avatar, :thumb) }
    when Cafe
      { type: "cafe", handle: target.handle, slug: target.slug, name: target.name, kind: target.kind, city_name: target.city_name }
    end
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
      cafe: { id: cafe.id, slug: cafe.slug, name: cafe.name, kind: cafe.kind, address: cafe.address, city_name: cafe.city_name }
    }.tap { _1[:user] = admin_user(claim.user) if admin }
  end

  # Usuario visto por un admin: el `user` público más email, admin, banned_at y created_at.
  def admin_user(user, **counts)
    self.user(user, **counts).merge(email: user.email, admin: user.admin?,
      banned_at: user.banned_at&.iso8601, created_at: user.created_at.iso8601)
  end

  # --- Chat (v7) ---

  # Mensaje. `blocked_ids` (Set) = usuarios con bloqueo de por medio con quien lo ve y `following_ids` (Set) = a
  # quién sigue: la calificación compartida de un bloqueado o de una cuenta privada que no sigue sale null, con
  # `checkin_unavailable: true` (v10). Los de sistema traen `body` ya traducido y `system: { event, target }`.
  def message(message, viewer: nil, blocked_ids: nil, following_ids: nil)
    blocked_ids ||= Chat.blocked_both_ways(viewer)
    following_ids ||= Chat.following_ids(viewer)
    deleted = message.deleted?
    checkin = shared_checkin(message.checkin, viewer, blocked_ids, following_ids)
    {
      id: message.id,
      conversation_id: message.conversation_id,
      kind: message.kind,
      body: message.system? ? system_text(message) : message.body,
      mentions: message.system? ? [] : mentions(message),
      photo_url: deleted ? nil : attachment_url(message.photo, :display),
      video_url: deleted ? nil : blob_url(message.video),
      poster_url: deleted ? nil : attachment_url(message.poster, :display),
      duration_ms: message.duration_ms,
      checkin: checkin,
      checkin_unavailable: message.kind == "checkin" && !deleted && checkin.nil?,
      story: story_summary(message.story),
      user: message.user && user_summary(message.user),
      system: message.system? ? { event: message.system_event, target: message.target_user && user_summary(message.target_user) } : nil,
      created_at: message.created_at.iso8601(3),
      deleted: deleted
    }
  end

  def messages(messages, viewer:)
    blocked_ids = Chat.blocked_both_ways(viewer)
    following_ids = Chat.following_ids(viewer)
    messages.map { message(_1, viewer: viewer, blocked_ids: blocked_ids, following_ids: following_ids) }
  end

  # Conversaciones vistas por `viewer` (sus filas de conversation_members, con :conversation). Todo por lote.
  # `members` = hasta 5 miembros activos además de ti (o todos, contigo incluido, con `all_members: true`).
  def conversations(members, viewer:, all_members: false)
    ids = members.map(&:conversation_id)
    return [] if ids.empty?

    everyone = ConversationMember.where(conversation_id: ids).includes(user: { avatar_attachment: :blob })
      .order(:joined_at, :id).group_by(&:conversation_id)
    last = Chat.last_messages(viewer, members)
    unread = Chat.unread_counts(viewer, ids)
    blocked_ids = Chat.blocked_both_ways(viewer)
    following_ids = Chat.following_ids(viewer)
    ActiveRecord::Associations::Preloader.new(records: members.map(&:conversation), associations: { avatar_attachment: :blob }).call

    members.map do |member|
      conversation = member.conversation
      rows = everyone.fetch(conversation.id, [])
      active = rows.reject(&:left?)
      others = rows.reject { _1.user_id == viewer.id }
      other = conversation.direct? ? others.first : nil
      listed = all_members ? active : active.reject { _1.user_id == viewer.id }.first(5)
      {
        id: conversation.id,
        kind: conversation.kind,
        title: conversation.direct? ? direct_title(other) : conversation.title,
        avatar_url: conversation.direct? ? (other && attachment_url(other.user.avatar, :thumb)) : attachment_url(conversation.avatar, :thumb),
        other_user: other && user_summary(other.user),
        members: listed.map { user_summary(_1.user).merge(role: _1.role) },
        members_count: active.size,
        last_message: last[conversation.id]&.then { message(_1, viewer: viewer, blocked_ids: blocked_ids, following_ids: following_ids) },
        unread_count: unread.fetch(conversation.id, 0),
        folder: member.folder,
        muted: member.muted?,
        role: member.role,
        seen_message_id: other&.last_read_message_id,
        created_at: conversation.created_at.iso8601(3),
        last_message_at: conversation.last_message_at&.iso8601(3)
      }
    end
  end

  # --- Stories (v7) ---

  # `viewed_ids` (Set) = las que ya vio quien pide. `views_count` solo para el autor (o `admin`).
  def story(story, viewer:, viewed_ids: Set.new, admin: false)
    {
      id: story.id,
      user: user_summary(story.user),
      media_type: story.media_type,
      media_url: story_media_url(story),
      poster_url: attachment_url(story.poster, :display),
      duration_ms: story.duration_ms,
      caption: story.caption,
      cafe: story.cafe && { id: story.cafe.id, slug: story.cafe.slug, name: story.cafe.name, kind: story.cafe.kind },
      drink: story.drink,
      created_at: story.created_at.iso8601(3),
      expires_at: story.expires_at.iso8601(3),
      expired: !story.live?,
      viewed: viewed_ids.include?(story.id)
    }.tap do |json|
      json[:views_count] = story.views_count if admin || viewer&.id == story.user_id
      # Solo el autor: en qué destacadas está (precargar :highlight_items en listas).
      json[:highlight_ids] = story.highlight_items.map(&:highlight_id).sort if viewer&.id == story.user_id
    end
  end

  # --- Destacadas (v8) ---

  # `stories_count` lo puede precalcular quien llama (listas); `cover_url` = miniatura cuadrada de la portada.
  def highlight(highlight, stories_count: nil)
    cover = highlight.cover_story
    {
      id: highlight.id,
      title: highlight.title,
      cover_story_id: highlight.cover_story_id,
      cover_url: cover && story_thumb_url(cover),
      stories_count: stories_count || highlight.items.size,
      updated_at: highlight.updated_at.iso8601(3)
    }
  end

  def highlights(highlights)
    counts = HighlightItem.where(highlight_id: highlights.map(&:id)).group(:highlight_id).count
    highlights.map { highlight(_1, stories_count: counts.fetch(_1.id, 0)) }
  end

  # Resumen de una story dentro de un mensaje (respuesta). null si ya expiró, se borró o el autor está suspendido.
  def story_summary(story)
    return unless story&.live? && !story.user.banned?

    { id: story.id, user_id: story.user_id, media_type: story.media_type, media_url: story_media_url(story),
      poster_url: attachment_url(story.poster, :display), expires_at: story.expires_at.iso8601(3) }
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

    # Con sesión, `my_claim` (status del último reclamo o null) y `can_edit` (ver Cafe#editable_by?).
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

    def direct_title(other)
      return I18n.t("chat.deleted_user") unless other

      other.user.display_name.presence || other.user.username
    end

    def system_text(message)
      handle = ->(user) { user&.username ? "@#{user.username}" : I18n.t("chat.deleted_user") }
      actor = handle.(message.user)
      target = handle.(message.target_user)
      I18n.t("chat.system.#{message.system_event}", actor: actor, target: target, title: message.body.to_s)
    end

    # La calificación compartida: null si ya no existe, su autor está suspendido, hay bloqueo con quien lo ve o
    # es de una cuenta privada que no sigue (v10).
    def shared_checkin(checkin, viewer, blocked_ids, following_ids)
      return if checkin.nil? || checkin.user.banned? || blocked_ids.include?(checkin.user_id)
      return unless checkin.user.content_visible_to?(viewer, following_ids: following_ids)

      checkin(checkin)
    end

    # Miniatura 300×300: la foto, o la portada del video (null si el video no trae portada).
    def story_thumb_url(story)
      story.video? ? attachment_url(story.poster, :thumb) : attachment_url(story.media, :thumb)
    end

    def story_media_url(story)
      story.video? ? blob_url(story.media) : attachment_url(story.media, :display)
    end

    # Archivo original (videos): redirige a R2.
    def blob_url(attachment)
      return unless attachment.attached?

      Rails.application.routes.url_helpers.rails_blob_url(attachment)
    end

    def attachment_url(attachment, variant)
      return if attachment.respond_to?(:attached?) && !attachment.attached?

      Rails.application.routes.url_helpers.rails_representation_url(attachment.variant(variant))
    end
end
