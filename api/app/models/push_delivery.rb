# Bitácora de cada push enviado (o fallido / saltado por falta de configuración) para el superadmin.
class PushDelivery < ApplicationRecord
  STATUSES = %w[sent failed skipped].freeze

  belongs_to :notification, optional: true
  belongs_to :device, optional: true
  belongs_to :user, optional: true

  RETENTION = 90.days
  CLEANUP_EVERY = 1.hour
  CLEANUP_BATCH = 1_000
  CLEANUP_MAX_BATCHES = 20

  validates :status, inclusion: { in: STATUSES }

  # Limpieza oportunista (v8): borra la bitácora de hace más de 90 días, en lotes, como mucho una vez por hora
  # (Rails.cache por proceso). Se llama al enviar un push; nunca levanta. Regresa cuántas filas borró.
  def self.cleanup_old!(now: Time.current)
    return 0 unless Rails.cache.write("push_deliveries/cleanup", now.to_i, unless_exist: true, expires_in: CLEANUP_EVERY)

    cutoff = now - RETENTION
    deleted = 0
    CLEANUP_MAX_BATCHES.times do
      count = where(id: where(created_at: ...cutoff).order(:id).limit(CLEANUP_BATCH).select(:id)).delete_all
      deleted += count
      break if count < CLEANUP_BATCH
    end
    deleted
  rescue StandardError => e
    Rails.logger.warn("[push] limpieza de push_deliveries falló: #{e.class}: #{e.message}")
    0
  end
end
