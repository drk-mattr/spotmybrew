ENV["RAILS_ENV"] ||= "test"
require_relative "../config/environment"
require "rails/test_help"
require "webmock/minitest"
require "httpx/adapters/webmock"

# El adaptador de HTTPX (push) se registra después de webmock/minitest: hay que volver a habilitarlo.
WebMock.enable!
WebMock.disable_net_connect!(allow_localhost: true)

module ActiveSupport
  class TestCase
    parallelize(workers: :number_of_processors)

    setup { Rails.cache.clear }

    def create_user(email: "rafa@example.com", username: "rafa", display_name: nil)
      User.create!(email: email, username: username, display_name: display_name)
    end

    def create_cafe(name: "Tostador Norte", place_id: "place_tostador", lat: 32.5149, lng: -117.0382)
      Cafe.create!(name: name, google_place_id: place_id, lat: lat, lng: lng, city: "tijuana", city_name: "Tijuana", country_code: "MX")
    end

    def places_fixture(name)
      File.read(Rails.root.join("test/fixtures/places/#{name}.json"))
    end
  end
end

module AuthHelpers
  def sign_in(user)
    _session, token = Session.start!(user, device_name: "test")
    { "Authorization" => "Bearer #{token}" }
  end
end

class ActionDispatch::IntegrationTest
  include AuthHelpers
end
