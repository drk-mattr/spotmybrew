require_relative "boot"

require "rails"
require "active_model/railtie"
require "active_job/railtie"
require "active_record/railtie"
require "active_storage/engine"
require "action_controller/railtie"
require "action_mailer/railtie"

Bundler.require(*Rails.groups)

module Spotmybrew
  # Idiomas del API (el primero es el default). Agregar uno = config/locales/<código>.yml + su código aquí.
  SUPPORTED_LOCALES = %w[es en].freeze

  class Application < Rails::Application
    config.load_defaults 8.0
    config.autoload_lib(ignore: %w[assets tasks])

    config.api_only = true
    config.time_zone = "America/Tijuana"

    config.i18n.available_locales = SUPPORTED_LOCALES
    config.i18n.default_locale = SUPPORTED_LOCALES.first.to_sym

    # Ciudad por defecto mientras solo operamos en Tijuana.
    config.x.default_city = ENV.fetch("DEFAULT_CITY", "tijuana")
  end
end
