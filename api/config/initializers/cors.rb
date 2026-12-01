# Solo la web puede llamar al API desde el navegador.
# Las apps nativas no pasan por CORS.
Rails.application.config.middleware.insert_before 0, Rack::Cors do
  allow do
    origins(*ENV.fetch("WEB_ORIGINS", "http://localhost:3001").split(","))

    resource "*",
      headers: :any,
      methods: %i[get post patch put delete options head],
      expose: %w[Retry-After]
  end
end
