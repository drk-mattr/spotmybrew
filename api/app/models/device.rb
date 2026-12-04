# Teléfono registrado para push. El token es único: si llega con otro usuario, se reasigna.
class Device < ApplicationRecord
  PLATFORMS = %w[ios android].freeze
  ENVIRONMENTS = %w[sandbox production].freeze

  belongs_to :user
  has_many :push_deliveries, dependent: :nullify

  validates :token, presence: true, length: { maximum: 512 }
  validates :platform, inclusion: { in: PLATFORMS }
  validates :environment, inclusion: { in: ENVIRONMENTS }, allow_nil: true
  validates :app_version, length: { maximum: 30 }

  def sandbox?
    environment == "sandbox"
  end
end
