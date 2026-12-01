# Código de 6 dígitos que se manda por email para entrar sin contraseña.
class LoginCode < ApplicationRecord
  TTL = 10.minutes
  MAX_ATTEMPTS = 5

  normalizes :email, with: ->(email) { email.strip.downcase }

  validates :email, presence: true, format: { with: URI::MailTo::EMAIL_REGEXP }

  scope :usable, -> { where(consumed_at: nil).where("expires_at > ?", Time.current).where("attempts < ?", MAX_ATTEMPTS) }

  # Crea un código nuevo y regresa el código en claro (solo para mandarlo por correo).
  def self.issue!(email)
    code = format("%06d", SecureRandom.random_number(1_000_000))
    record = create!(email: email, code_digest: digest(code), expires_at: TTL.from_now)
    [ record, code ]
  end

  # Regresa true si el código es válido y lo marca como usado.
  def self.redeem(email, code)
    record = usable.where(email: email.to_s.strip.downcase).order(created_at: :desc).first
    return false unless record

    record.increment!(:attempts)
    if ActiveSupport::SecurityUtils.secure_compare(record.code_digest, digest(code.to_s.strip))
      record.update!(consumed_at: Time.current)
      true
    else
      false
    end
  end

  def self.digest(code)
    OpenSSL::HMAC.hexdigest("SHA256", Rails.application.secret_key_base, code)
  end
end
