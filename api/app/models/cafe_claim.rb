# Solicitud para administrar un lugar ("¿Es tu lugar? Reclámalo"). Un admin la aprueba (el usuario queda
# como dueño: cafes.owner_id) o la rechaza; en los dos casos el usuario recibe un aviso kind "claim".
class CafeClaim < ApplicationRecord
  STATUSES = %w[pending approved rejected].freeze
  ROLES = %w[dueño gerente empleado].freeze

  belongs_to :cafe
  belongs_to :user
  belongs_to :reviewed_by, class_name: "User", optional: true
  has_many :notifications, as: :subject, dependent: :delete_all

  normalizes :role, with: ->(role) { role.strip.downcase }
  normalizes :contact_phone, :message, :reject_reason, with: ->(value) { value.strip.presence }

  validates :status, inclusion: { in: STATUSES }
  validates :role, inclusion: { in: ROLES, message: "debe ser dueño, gerente o empleado" }
  validates :contact_phone, length: { maximum: 30 }
  validates :message, length: { maximum: 500 }
  validates :reject_reason, length: { maximum: 500 }
  validate :claimable, on: :create

  after_create_commit :notify_moderators

  scope :pending, -> { where(status: "pending") }

  def pending?
    status == "pending"
  end

  # Aprueba: el usuario queda como dueño del lugar y se rechazan los demás reclamos pendientes del lugar.
  def approve!(admin)
    transaction do
      cafe.lock!
      raise ActiveRecord::RecordInvalid, error_record("Este lugar ya tiene dueño") if cafe.owner_id && cafe.owner_id != user_id

      cafe.update!(owner: user)
      review!(admin, "approved")
      cafe.claims.pending.where.not(id: id).find_each { _1.reject!(admin, reason: "Otra persona ya administra este lugar") }
    end
    self
  end

  def reject!(admin, reason: nil)
    transaction { review!(admin, "rejected", reject_reason: reason) }
    self
  end

  private
    def review!(admin, status, **attrs)
      raise ActiveRecord::RecordInvalid, error_record("Este reclamo ya fue revisado") unless pending?

      update!(status: status, reviewed_by: admin, reviewed_at: Time.current, **attrs)
      Notification.create!(recipient: user, actor: admin, kind: "claim", subject: self)
    end

    def error_record(message)
      errors.add(:base, message)
      self
    end

    def claimable
      return unless cafe && user

      errors.add(:base, "Este lugar ya tiene dueño") if cafe.owner_id
      errors.add(:base, "Ya tienes una solicitud en revisión para este lugar") if CafeClaim.pending.exists?(cafe: cafe, user: user)
    end

    def notify_moderators
      ClaimMailer.created(self).deliver_later if ENV["REPORTS_EMAIL"].present?
    end
end
