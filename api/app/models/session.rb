# Sesión de un dispositivo. El token en claro solo se entrega una vez; aquí se guarda su digest.
class Session < ApplicationRecord
  belongs_to :user

  def self.start!(user, device_name: nil)
    token = SecureRandom.base58(40)
    session = create!(user: user, token_digest: digest(token), device_name: device_name.to_s.first(120), last_used_at: Time.current)
    [ session, token ]
  end

  def self.find_by_token(token)
    return if token.blank?

    find_by(token_digest: digest(token))
  end

  def self.digest(token)
    Digest::SHA256.hexdigest(token)
  end

  def touch_usage!
    update_column(:last_used_at, Time.current) if last_used_at.nil? || last_used_at < 1.hour.ago
  end
end
