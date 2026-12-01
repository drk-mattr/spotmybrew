# Necesario para generar URLs absolutas de fotos y avatares en las respuestas JSON.
Rails.application.config.after_initialize do
  # Si API_HOST trae varios dominios, el primero es el canónico.
  host = ENV.fetch("API_HOST") { Rails.env.production? ? "api.spotmybrew.com" : "localhost:3000" }.split(",").first.strip
  protocol = Rails.env.production? ? "https" : "http"
  Rails.application.routes.default_url_options = { host: host, protocol: protocol }
end
