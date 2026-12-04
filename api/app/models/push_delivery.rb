# Bitácora de cada push enviado (o fallido / saltado por falta de configuración) para el superadmin.
class PushDelivery < ApplicationRecord
  STATUSES = %w[sent failed skipped].freeze

  belongs_to :notification, optional: true
  belongs_to :device, optional: true
  belongs_to :user, optional: true

  validates :status, inclusion: { in: STATUSES }
end
