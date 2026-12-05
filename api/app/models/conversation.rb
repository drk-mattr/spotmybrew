# Conversación del chat: directa (dos personas, a lo más una por par) o de grupo (3..50 miembros, con admins).
# Cada miembro tiene su bandeja (inbox | strangers), su último mensaje leído y su silencio.
class Conversation < ApplicationRecord
  KINDS = %w[direct group].freeze
  MAX_MEMBERS = 50
  TITLE_MAX = 60

  class NotAllowed < StandardError; end

  belongs_to :created_by, class_name: "User", optional: true
  has_many :members, class_name: "ConversationMember", dependent: :delete_all
  has_many :active_members, -> { where(left_at: nil) }, class_name: "ConversationMember", inverse_of: :conversation
  has_many :messages, dependent: :destroy

  has_one_attached :avatar do |attachable|
    attachable.variant :thumb, resize_to_fill: [ 400, 400 ], format: :jpeg, saver: { quality: 85 }
  end

  normalizes :title, with: ->(title) { title.to_s.squish.presence }

  validates :kind, inclusion: { in: KINDS }
  validates :title, length: { maximum: TITLE_MAX }
  validate :avatar_is_an_image

  def direct? = kind == "direct"
  def group? = kind == "group"

  def self.direct_key(a, b)
    [ a.id, b.id ].sort.join(":")
  end

  # La conversación directa entre `sender` y `other` (la crea si no existe). Si `sender` la había dejado,
  # vuelve a entrar. Lanza NotAllowed si hay bloqueo, el otro está suspendido o es uno mismo.
  def self.direct_between!(sender, other)
    raise NotAllowed, I18n.t("api.cannot_message") if other.nil? || other.id == sender.id || other.banned? ||
      other.username.nil? || Block.between?(sender, other)

    key = direct_key(sender, other)
    conversation = find_by(direct_key: key) || begin
      transaction(requires_new: true) do
        create!(kind: "direct", direct_key: key, created_by: sender).tap do |created|
          created.members.create!(user: sender, joined_at: Time.current, folder: "inbox")
          created.members.create!(user: other, joined_at: Time.current, folder: ConversationMember.folder_for(other, sender))
        end
      end
    rescue ActiveRecord::RecordNotUnique
      find_by!(direct_key: key)
    end
    conversation.members.find_by(user_id: sender.id)&.then { _1.rejoin!(by: sender) if _1.left? }
    conversation
  end

  # Grupo nuevo con `creator` (admin) y `users`. Un mensaje de sistema "@ana creó el grupo".
  def self.create_group!(creator, users, title: nil)
    raise NotAllowed, I18n.t("api.too_many_members", count: MAX_MEMBERS) if users.size + 1 > MAX_MEMBERS

    users.each { check_addable!(creator, _1) }
    transaction do
      conversation = create!(kind: "group", title: title, created_by: creator)
      conversation.members.create!(user: creator, role: "admin", folder: "inbox", joined_at: Time.current)
      users.each do |user|
        conversation.members.create!(user: user, folder: ConversationMember.folder_for(user, creator), joined_at: Time.current)
      end
      conversation.messages.create!(user: creator, kind: "system", system_event: "created")
      conversation
    end
  end

  def self.check_addable!(adder, user)
    if user.id == adder.id || user.banned? || user.username.nil? || Block.between?(adder, user)
      raise NotAllowed, I18n.t("api.cannot_add_member", username: user.username || user.id)
    end
  end

  # Manda un mensaje de `sender` (miembro activo). En un direct: no si hay bloqueo o el otro está suspendido
  # o borró su cuenta; si el otro había dejado el chat, vuelve a aparecerle.
  def post!(sender, **attrs)
    member_for(sender) or raise ActiveRecord::RecordNotFound
    transaction do
      if direct?
        other = members.where.not(user_id: sender.id).includes(:user).first
        raise NotAllowed, I18n.t("api.cannot_message") if other.nil? || other.user.banned? || Block.between?(sender, other.user)

        other.rejoin!(by: sender) if other.left?
      end
      messages.create!(user: sender, **attrs)
    end
  end

  def member_for(user)
    user && members.find_by(user_id: user.id, left_at: nil)
  end

  def admin?(user)
    group? && members.exists?(user_id: user.id, left_at: nil, role: "admin")
  end

  # El otro usuario de una conversación directa (nil si borró su cuenta).
  def other_user(viewer)
    members.where.not(user_id: viewer.id).first&.user
  end

  # Agrega personas a un grupo (solo admins). Los que ya están se ignoran; los que se habían salido vuelven.
  def add_members!(adder, users)
    raise NotAllowed, I18n.t("api.not_a_group") unless group?
    raise NotAllowed, I18n.t("api.group_admin_only") unless admin?(adder)

    current = active_members.pluck(:user_id).to_set
    users = users.reject { current.include?(_1.id) }
    raise NotAllowed, I18n.t("api.too_many_members", count: MAX_MEMBERS) if current.size + users.size > MAX_MEMBERS

    users.each { self.class.check_addable!(adder, _1) }
    transaction do
      users.each do |user|
        member = members.find_or_initialize_by(user: user)
        member.update!(left_at: nil, joined_at: Time.current, role: "member", last_read_message_id: nil,
          folder: ConversationMember.folder_for(user, adder, conversation: self), stranger_push_at: nil)
        messages.create!(user: adder, kind: "system", system_event: "added", target_user: user)
      end
    end
    users
  end

  # `remover` saca a `user`: si es uno mismo es salirse (cualquiera); si no, solo un admin del grupo.
  def remove_member!(remover, user)
    member = member_for(user) or raise ActiveRecord::RecordNotFound
    if remover.id != user.id
      raise NotAllowed, I18n.t("api.not_a_group") unless group?
      raise NotAllowed, I18n.t("api.group_admin_only") unless admin?(remover)
    end

    transaction do
      member.update!(left_at: Time.current, viewing_at: nil)
      if group?
        messages.create!(user: remover, kind: "system", system_event: remover.id == user.id ? "left" : "removed",
          target_user: remover.id == user.id ? nil : user)
        ensure_admin!
      end
    end
    member
  end

  # Si el grupo se quedó sin admins, el miembro más antiguo pasa a serlo.
  def ensure_admin!
    return if active_members.where(role: "admin").exists?

    active_members.order(:joined_at, :id).first&.update!(role: "admin")
  end

  def rename!(user, title)
    raise NotAllowed, I18n.t("api.not_a_group") unless group?
    raise NotAllowed, I18n.t("api.group_admin_only") unless admin?(user)

    transaction do
      update!(title: title)
      messages.create!(user: user, kind: "system", system_event: "renamed", body: self.title)
    end
  end

  def change_avatar!(user, signed_id)
    raise NotAllowed, I18n.t("api.not_a_group") unless group?
    raise NotAllowed, I18n.t("api.group_admin_only") unless admin?(user)

    transaction do
      if signed_id.present?
        update!(avatar: signed_id)
      elsif avatar.attached?
        avatar.purge_later
      end
      messages.create!(user: user, kind: "system", system_event: "avatar")
    end
  end

  private
    def avatar_is_an_image
      return unless avatar.attached?

      errors.add(:avatar, :image_type) unless avatar.blob.content_type.in?(Checkin::PHOTO_TYPES)
      errors.add(:avatar, :too_heavy) if avatar.blob.byte_size > Checkin::PHOTO_MAX_BYTES
    end
end
