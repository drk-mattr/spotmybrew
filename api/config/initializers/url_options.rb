# Necesario para generar URLs absolutas de fotos y avatares en las respuestas JSON.
Rails.application.config.after_initialize do
  host = ENV.fetch("API_HOST") { Rails.env.production? ? "api.spotmybrew.com" : "localhost:3000" }
  protocol = Rails.env.production? ? "https" : "http"
  Rails.application.routes.default_url_options = { host: host, protocol: protocol }
end
