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
  class Application < Rails::Application
    config.load_defaults 8.0
    config.autoload_lib(ignore: %w[assets tasks])

    config.api_only = true
    config.time_zone = "America/Tijuana"

    # Ciudad por defecto mientras solo operamos en Tijuana.
    config.x.default_city = ENV.fetch("DEFAULT_CITY", "tijuana")
  end
end
