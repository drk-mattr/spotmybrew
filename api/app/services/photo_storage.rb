# ¿Se pueden subir fotos? En producción las fotos van a R2 y sin sus credenciales el SDK de AWS
# termina buscando un instance profile y falla; mejor responder claro (503) y avisar en el log una vez.
module PhotoStorage
  REQUIRED_ENV = %w[R2_ENDPOINT R2_ACCESS_KEY_ID R2_SECRET_ACCESS_KEY].freeze
  ERROR_MESSAGE = "Las fotos no están disponibles por ahora. Publica sin foto o intenta más tarde.".freeze
  ERROR_CODE = "uploads_unavailable".freeze

  mattr_accessor :warned, default: false

  def self.available?
    return true unless r2?

    missing = REQUIRED_ENV.select { ENV[_1].blank? }
    warn_once("faltan #{missing.join(', ')}") if missing.any?
    missing.empty?
  end

  # Errores del SDK de AWS (credenciales, firma, red) al preparar la subida.
  def self.storage_error?(error)
    error.class.name.to_s.start_with?("Aws::", "Seahorse::")
  end

  def self.warn_once(reason)
    return if warned

    self.warned = true
    Rails.logger.warn("[uploads] Las fotos no están disponibles: #{reason}. Configura R2_ENDPOINT, R2_ACCESS_KEY_ID y R2_SECRET_ACCESS_KEY.")
  end

  def self.r2?
    Rails.configuration.active_storage.service.to_s == "r2"
  end
end
