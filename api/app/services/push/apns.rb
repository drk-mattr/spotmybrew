# APNs por HTTP/2 con token (.p8). ENV: APNS_KEY (contenido del .p8), APNS_KEY_ID, APNS_TEAM_ID, APNS_TOPIC.
# El `environment` del dispositivo decide el host (sandbox / producción).
module Push
  class Apns
    HOSTS = { "sandbox" => "https://api.sandbox.push.apple.com", "production" => "https://api.push.apple.com" }.freeze
    ENV_KEYS = %w[APNS_KEY APNS_KEY_ID APNS_TEAM_ID APNS_TOPIC].freeze
    # Apple pide renovar el token entre 20 y 60 minutos.
    TOKEN_TTL = 50.minutes
    INVALID_REASONS = %w[BadDeviceToken Unregistered DeviceTokenNotForTopic ExpiredToken].freeze

    @mutex = Mutex.new

    class << self
      def configured?
        missing_env.empty?
      end

      def missing_env
        ENV_KEYS.select { ENV[_1].blank? }
      end

      # JWT del proveedor, cacheado por proceso.
      def provider_token
        @mutex.synchronize do
          if @token.nil? || @issued_at < TOKEN_TTL.ago
            key = OpenSSL::PKey::EC.new(ENV.fetch("APNS_KEY").gsub("\\n", "\n"))
            @issued_at = Time.current
            @token = Push.jwt({ iss: ENV.fetch("APNS_TEAM_ID"), iat: @issued_at.to_i }, key, kid: ENV.fetch("APNS_KEY_ID"))
          end
          @token
        end
      end

      def reset!
        @mutex.synchronize { @token = nil }
      end
    end

    def deliver(device, message)
      host = HOSTS.fetch(device.sandbox? ? "sandbox" : "production")
      payload = {
        aps: { alert: { title: message.title, body: message.body }, badge: message.badge, sound: "default" }.compact
      }.merge(message.data)
      response = Push.http.post("#{host}/3/device/#{device.token}", json: payload, headers: {
        "authorization" => "bearer #{self.class.provider_token}",
        "apns-topic" => ENV.fetch("APNS_TOPIC"),
        "apns-push-type" => "alert",
        "apns-priority" => "10"
      })
      status, body = Push.parse(response)
      return Result.sent if status == 200

      reason = body["reason"].to_s
      self.class.reset! if reason.in?(%w[ExpiredProviderToken InvalidProviderToken])
      return Result.invalid(reason.presence || status) if status == 410 || reason.in?(INVALID_REASONS)

      Result.failed("#{status} #{reason}".strip)
    end
  end
end
