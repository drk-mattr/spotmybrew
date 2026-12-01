require "active_support/core_ext/integer/time"

Rails.application.configure do
  config.enable_reloading = false
  config.eager_load = true
  config.consider_all_requests_local = false

  # DO App Platform termina TLS antes de llegar a Puma.
  config.assume_ssl = true
  config.force_ssl = true
  config.ssl_options = { redirect: { exclude: ->(request) { request.path == "/up" } } }

  config.log_tags = [ :request_id ]
  config.logger = ActiveSupport::TaggedLogging.logger(STDOUT)
  config.log_level = ENV.fetch("RAILS_LOG_LEVEL", "info")
  config.silence_healthcheck_path = "/up"

  config.cache_store = :memory_store, { size: 64.megabytes }
  config.active_storage.service = :r2
  config.active_job.queue_adapter = :async

  config.action_mailer.default_url_options = { host: ENV.fetch("APP_HOST", "spotmybrew.com") }
  config.action_mailer.delivery_method = :smtp
  config.action_mailer.smtp_settings = {
    # Por defecto Resend: basta con RESEND_API_KEY.
    address: ENV.fetch("SMTP_ADDRESS", "smtp.resend.com"),
    port: ENV.fetch("SMTP_PORT", 587).to_i,
    user_name: ENV.fetch("SMTP_USERNAME", "resend"),
    password: ENV["SMTP_PASSWORD"] || ENV["RESEND_API_KEY"],
    authentication: :plain,
    enable_starttls_auto: true
  }

  config.i18n.fallbacks = true
  config.active_support.report_deprecations = false
  config.active_record.dump_schema_after_migration = false
  config.active_record.attributes_for_inspect = [ :id ]

  # API_HOST acepta varios dominios separados por coma (p. ej. "api.spotmybrew.com,spotmybrew.com").
  config.hosts = [ *ENV.fetch("API_HOST", "api.spotmybrew.com").split(",").map(&:strip), /.*\.ondigitalocean\.app/ ]
  config.host_authorization = { exclude: ->(request) { request.path == "/up" } }
end
