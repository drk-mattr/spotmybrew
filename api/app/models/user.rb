class User < ApplicationRecord
  USERNAME_FORMAT = /\A[a-z0-9_]{3,20}\z/
  # Chocan con rutas (/v1/users/search).
  RESERVED_USERNAMES = %w[search].freeze
  INVITE_BASE_URL = "https://spotmybrew.com/i"
  # Avisos push que se pueden apagar (uno por kind de notificación). Default: todos prendidos.
  # `follow_request` (v10) también controla el push de `follow_accepted`.
  PUSH_KINDS = %w[follow follow_request like comment repost friend_post claim message invite_joined nearby mention].freeze
  # Los que vienen apagados si el usuario no los ha tocado. `nearby` (v9) no es un push del servidor: es la
  # preferencia de los avisos locales de lugares cerca de iOS, guardada aquí para sincronizarla entre dispositivos.
  PUSH_OFF_BY_DEFAULT = %w[nearby].freeze

  has_many :sessions, dependent: :destroy
  has_many :devices, dependent: :delete_all
  has_many :checkins, dependent: :destroy
  has_many :active_follows, class_name: "Follow", foreign_key: :follower_id, dependent: :destroy, inverse_of: :follower
  has_many :passive_follows, class_name: "Follow", foreign_key: :followed_id, dependent: :destroy, inverse_of: :followed
  has_many :following, through: :active_follows, source: :followed
  has_many :followers, through: :passive_follows, source: :follower
  has_many :notifications, foreign_key: :recipient_id, dependent: :delete_all, inverse_of: :recipient
  has_many :active_blocks, class_name: "Block", foreign_key: :blocker_id, dependent: :delete_all, inverse_of: :blocker
  has_many :passive_blocks, class_name: "Block", foreign_key: :blocked_id, dependent: :delete_all, inverse_of: :blocked
  has_many :reports, foreign_key: :reporter_id, dependent: :delete_all, inverse_of: :reporter
  has_many :reports_against, class_name: "Report", as: :target, dependent: :delete_all
  has_many :likes, dependent: :destroy
  # Uno por uno: cada uno recalcula el contador del check-in ajeno.
  has_many :comments, dependent: :destroy
  has_many :reposts, dependent: :destroy
  has_many :favorites, dependent: :delete_all
  has_many :sent_notifications, class_name: "Notification", foreign_key: :actor_id, dependent: :delete_all, inverse_of: :actor
  has_many :cafe_claims, dependent: :destroy
  has_many :conversation_members, dependent: :delete_all
  has_many :messages, dependent: nil # se quedan como "Usuario eliminado · Mensaje eliminado" (FK nullify)
  # Antes que las stories: así borrar la cuenta no reacomoda portadas de destacadas que se van a ir.
  has_many :highlights, dependent: :delete_all
  has_many :stories, dependent: :destroy
  has_many :story_views, dependent: :destroy
  has_many :suggestion_dismissals, dependent: :delete_all
  has_many :sent_follow_requests, class_name: "FollowRequest", foreign_key: :requester_id, dependent: :delete_all, inverse_of: :requester
  has_many :received_follow_requests, class_name: "FollowRequest", foreign_key: :target_id, dependent: :delete_all, inverse_of: :target
  belongs_to :invited_by, class_name: "User", optional: true
  has_many :invitees, class_name: "User", foreign_key: :invited_by_id, dependent: nil, inverse_of: :invited_by # FK nullify
  has_many :mentions_received, class_name: "Mention", as: :mentionable, dependent: :delete_all
  has_many :owned_cafes, class_name: "Cafe", foreign_key: :owner_id, dependent: :nullify, inverse_of: :owner

  # Cuadrada 400×400 en JPEG (también convierte HEIC/WEBP).
  has_one_attached :avatar do |attachable|
    attachable.variant :thumb, resize_to_fill: [ 400, 400 ], format: :jpeg, saver: { quality: 85 }
    # Para verla en grande (v12).
    attachable.variant :display, resize_to_limit: [ 1200, 1200 ], format: :jpeg, saver: { quality: 85 }
  end

  normalizes :email, with: ->(email) { email.strip.downcase }
  normalizes :username, with: ->(username) { username.strip.downcase.delete_prefix("@") }

  validates :email, presence: true, uniqueness: true, format: { with: URI::MailTo::EMAIL_REGEXP }
  validates :username, uniqueness: true, format: { with: USERNAME_FORMAT, message: :username_format }, allow_nil: true
  validates :username, exclusion: { in: RESERVED_USERNAMES, message: :not_available }, allow_nil: true
  # Un solo espacio de nombres con los @ de los lugares (Handle).
  validate :username_not_a_place, if: -> { username.present? && will_save_change_to_username? }
  validates :display_name, length: { maximum: 60 }
  validates :locale, inclusion: { in: ->(_) { Locales.codes }, message: :not_available }, allow_nil: true
  validate :avatar_is_an_image

  before_save :set_normalized_display_name, if: :display_name_changed?
  # Nadie se queda sin @usuario: al crear la cuenta se le pone uno automático (UsernameGenerator).
  before_validation :assign_generated_username, on: :create, if: -> { username.nil? }
  # Invitación (v8): al elegir su username por primera vez sigue a quien lo invitó y a él le llega el aviso.
  # Cuenta privada → pública (v10): se aprueban todas las solicitudes pendientes.
  after_update :approve_pending_follow_requests, if: -> { saved_change_to_private?(from: true, to: false) }
  after_update_commit :welcome_from_invite, if: -> { invited_by_id && chose_first_username? }

  # Amigos = follow mutuo. Una consulta: los que me siguen y a quienes yo también sigo.
  scope :friends_of, ->(user) {
    joins(:active_follows).where(follows: { followed_id: user.id })
      .where(id: Follow.where(follower_id: user.id).select(:followed_id))
  }

  # Personas cuyo username o nombre contiene `query` (sin acentos ni mayúsculas; "@ana" = "ana").
  scope :matching, ->(query) {
    phrase = Drink.normalize_name(query).delete_prefix("@").strip
    next none if phrase.empty?

    like = "%#{sanitize_sql_like(phrase)}%"
    where("users.username LIKE :q OR users.normalized_display_name LIKE :q", q: like)
  }

  scope :banned, -> { where.not(banned_at: nil) }
  scope :not_banned, -> { where(banned_at: nil) }

  # Sin los usuarios suspendidos ni (con sesión) los que `viewer` bloqueó o lo bloquearon.
  scope :without_blocks_with, ->(viewer) {
    next not_banned unless viewer

    not_banned.where.not(id: Block.where(blocker_id: viewer.id).select(:blocked_id))
      .where.not(id: Block.where(blocked_id: viewer.id).select(:blocker_id))
  }

  # Cuentas cuyo contenido (check-ins, fotos, reposts, stories, destacadas, listas de seguidores) puede ver
  # `viewer` por privacidad (v10): las públicas, la suya, las que sigue; un admin ve todas. Sin sesión, solo las
  # públicas. No filtra bloqueos ni suspendidos (eso es `without_blocks_with`).
  scope :sharing_with, ->(viewer) {
    next where(private: false) unless viewer
    next all if viewer.admin?

    where("users.private = FALSE OR users.id = :me OR users.id IN (SELECT followed_id FROM follows WHERE follower_id = :me)", me: viewer.id)
  }
  # Lo de arriba más sin suspendidos ni bloqueos en cualquier dirección: de quién puede ver contenido `viewer`.
  scope :content_visible_to, ->(viewer) { without_blocks_with(viewer).sharing_with(viewer) }

  # Emails de ADMIN_EMAILS (separados por comas, sin distinguir mayúsculas).
  def self.admin_emails
    ENV["ADMIN_EMAILS"].to_s.split(",").map { _1.strip.downcase }.reject(&:empty?)
  end

  # Se vuelve admin si su email está en ADMIN_EMAILS. Sacarlo de la lista no le quita el admin.
  def promote_admin_from_env!
    update_column(:admin, true) if !self[:admin] && email.to_s.downcase.in?(self.class.admin_emails)
    self
  end

  # Correos de SUPERADMIN_EMAILS (separados por comas, sin distinguir mayúsculas).
  def self.superadmin_emails
    ENV["SUPERADMIN_EMAILS"].to_s.split(",").map { _1.strip.downcase }.reject(&:empty?)
  end

  # Superadmin se calcula del env (no se guarda) y también es admin.
  def superadmin?
    email.present? && email.to_s.downcase.in?(self.class.superadmin_emails)
  end

  def admin?
    self[:admin] || superadmin?
  end

  # { "follow" => true, … } con todos los kinds (los que no ha tocado salen prendidos, salvo PUSH_OFF_BY_DEFAULT).
  def push_preferences
    PUSH_KINDS.index_with { push_settings.fetch(_1, !_1.in?(PUSH_OFF_BY_DEFAULT)) != false }
  end

  def push_enabled?(kind)
    push_preferences.fetch(kind.to_s, false)
  end

  def banned?
    banned_at.present?
  end

  # Badge del ícono (iOS): avisos sin leer + conversaciones de la bandeja con mensajes sin leer.
  def badge_count
    notifications.visible_to(self).unread.count + Chat.unread_folders(self)["inbox"]
  end

  # Suspende la cuenta: se borran sus sesiones y su contenido deja de verse (como un bloqueo global);
  # los lugares y bebidas donde calificó se recalculan sin sus check-ins.
  def ban!
    transaction do
      update_columns(banned_at: Time.current, updated_at: Time.current)
      sessions.delete_all
      devices.delete_all
      recalculate_rated_stats!
    end
  end

  def unban!
    transaction do
      update_columns(banned_at: nil, updated_at: Time.current)
      recalculate_rated_stats!
    end
  end

  def following?(other)
    active_follows.exists?(followed_id: other.id)
  end

  # Si `viewer` puede ver el contenido de esta cuenta por privacidad (v10; ver `sharing_with`).
  # `following_ids` (Set) evita la consulta en listas.
  def content_visible_to?(viewer, following_ids: nil)
    return true unless private?
    return false unless viewer
    return true if viewer.id == id || viewer.admin?

    following_ids ? following_ids.include?(id) : viewer.following?(self)
  end

  # "none" | "requested" | "following" de `viewer` hacia esta cuenta.
  def follow_status_for(viewer)
    return "following" if viewer.following?(self)

    viewer.sent_follow_requests.exists?(target_id: id) ? "requested" : "none"
  end

  def blocking?(other)
    active_blocks.exists?(blocked_id: other.id)
  end

  # Ids de los usuarios que bloqueé (subconsulta, para excluir su contenido de lo que veo).
  def blocked_ids
    active_blocks.select(:blocked_id)
  end

  # Link para invitar amigos (null mientras no elija su username: el automático puede cambiar).
  def invite_url
    "#{INVITE_BASE_URL}/#{username}" unless needs_username?
  end

  # Cuántos crearon su cuenta con tu link (y ya eligieron username, no el automático; sin suspendidos).
  def invited_count
    invitees.not_banned.where.not(username: nil).where(username_generated: false).count
  end

  # `ref` (username) de quien invitó a esta cuenta recién creada. Inválido, suspendido o sin username → se ignora.
  def attribute_invite!(ref)
    handle = ref.to_s.strip.downcase.delete_prefix("@")
    return if handle.empty? || invited_by_id

    inviter = User.not_banned.find_by(username: handle)
    update_column(:invited_by_id, inviter.id) if inviter && inviter.id != id
  end

  def refresh_counts!
    update_columns(
      checkins_count: checkins.count,
      cafes_count: checkins.distinct.count(:cafe_id),
      updated_at: Time.current
    )
  end

  # Borra la cuenta y todo lo suyo para siempre (Apple 5.1.1(v)): sesiones, check-ins con sus fotos,
  # follows y avisos en los dos sentidos y códigos de acceso. Los lugares y bebidas que dio de alta se quedan
  # sin autor. Los check-ins se borran uno por uno (para purgar fotos) sin recalcular en cada uno; al final
  # se recalcula una sola vez cada lugar y bebida afectados.
  def destroy_account!
    cafe_ids = checkins.distinct.pluck(:cafe_id)
    drink_ids = checkins.where.not(drink_id: nil).distinct.pluck(:drink_id)

    transaction do
      checkins.includes(photo_attachment: :blob).find_each do |checkin|
        checkin.skip_stats = true
        checkin.destroy!
      end
      Cafe.where(created_by_id: id).update_all(created_by_id: nil)
      leave_conversations!
      Drink.where(created_by_id: id).update_all(created_by_id: nil)
      LoginCode.where(email: email).delete_all
      destroy!

      Cafe.where(id: cafe_ids).find_each(&:recalculate_stats!)
      Drink.where(id: drink_ids).find_each(&:recalculate_stats!)
    end
  end

  # Al borrar la cuenta: sus mensajes quedan como "Usuario eliminado · Mensaje eliminado" (sin contenido, la
  # fila se queda para el hilo) y los grupos donde era el único admin pasan a otro miembro.
  def leave_conversations!
    now = Time.current
    ActiveStorage::Attachment.where(record_type: "Message", record_id: messages.select(:id)).find_each(&:purge_later)
    messages.where(deleted_at: nil).where.not(kind: "system")
      .update_all(body: nil, checkin_id: nil, story_id: nil, duration_ms: nil, deleted_at: now, updated_at: now)
    group_ids = conversation_members.active.where(role: "admin").pluck(:conversation_id)
    conversation_members.update_all(left_at: now)
    Conversation.where(id: group_ids, kind: "group").find_each(&:ensure_admin!)
  end

  # Recalcula los lugares y bebidas donde calificó (al banear o desbanear).
  def recalculate_rated_stats!
    Cafe.where(id: checkins.select(:cafe_id)).find_each(&:recalculate_stats!)
    Drink.where(id: checkins.where.not(drink_id: nil).select(:drink_id)).find_each(&:recalculate_stats!)
  end

  # Todavía no elige su @usuario (no tiene, o tiene el automático): las apps le piden "Elige tu @usuario".
  def needs_username?
    username.nil? || username_generated?
  end

  private
    def assign_generated_username
      self.username = UsernameGenerator.generate
      self.username_generated = true
    end

    # Primera vez que elige su @usuario: deja el automático (o, en cuentas viejas, pasa de no tener a tener).
    def chose_first_username?
      saved_change_to_username_generated?(from: true, to: false) ||
        (saved_change_to_username? && username_before_last_save.nil?)
    end

    def username_not_a_place
      errors.add(:username, :not_available) if Cafe.exists?(handle: username.downcase)
    end

    # Cada quien recibe un solo aviso `follow_accepted` (con push si lo tiene prendido).
    def approve_pending_follow_requests
      received_follow_requests.includes(:requester, :target).find_each(&:approve!)
    end

    def welcome_from_invite
      inviter = invited_by
      return if inviter.nil? || inviter.banned? || Block.between?(self, inviter)

      follow = active_follows.find_or_initialize_by(followed: inviter)
      follow.skip_notification = true
      follow.save if follow.new_record?
      Notification.deliver(recipient: inviter, actor: self, kind: "invite_joined", dedupe_window: nil)
    rescue ActiveRecord::RecordNotUnique
      nil
    end

    def set_normalized_display_name
      self.normalized_display_name = display_name.present? ? Drink.normalize_name(display_name) : nil
    end

    def avatar_is_an_image
      return unless avatar.attached?

      unless avatar.blob.content_type.in?(Checkin::PHOTO_TYPES)
        errors.add(:avatar, :image_type)
      end
      errors.add(:avatar, :too_heavy) if avatar.blob.byte_size > Checkin::PHOTO_MAX_BYTES
    end
end
