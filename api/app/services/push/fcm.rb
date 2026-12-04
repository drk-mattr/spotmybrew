# Firebase Cloud Messaging (HTTP v1). ENV: FCM_PROJECT_ID, FCM_SERVICE_ACCOUNT_JSON (el JSON completo de la
# cuenta de servicio). El access token de OAuth se pide con un JWT firmado por la cuenta y se cachea.
module Push
  class Fcm
    ENV_KEYS = %w[FCM_PROJECT_ID FCM_SERVICE_ACCOUNT_JSON].freeze
    SCOPE = "https://www.googleapis.com/auth/firebase.messaging".freeze
    TOKEN_URL = "https://oauth2.googleapis.com/token".freeze

    @mutex = Mutex.new

    class << self
      def configured?
        missing_env.empty?
      end

      def missing_env
        missing = ENV_KEYS.select { ENV[_1].blank? }
        missing << "FCM_SERVICE_ACCOUNT_JSON (inválido)" if missing.empty? && service_account.nil?
        missing
      end

      def service_account
        json = JSON.parse(ENV["FCM_SERVICE_ACCOUNT_JSON"].to_s)
        json if json.is_a?(Hash) && json["private_key"].present? && json["client_email"].present?
      rescue JSON::ParserError
        nil
      end

      # Access token de Google (1 h); se renueva 5 min antes.
      def access_token
        @mutex.synchronize do
          if @token.nil? || @expires_at < 5.minutes.from_now
            @token, @expires_at = fetch_access_token
          end
          @token
        end
      end

      def reset!
        @mutex.synchronize { @token = nil }
      end

      private
        def fetch_access_token
          account = service_account
          now = Time.current.to_i
          token_uri = account["token_uri"].presence || TOKEN_URL
          assertion = Push.jwt({ iss: account["client_email"], scope: SCOPE, aud: token_uri, iat: now, exp: now + 3600 },
            OpenSSL::PKey::RSA.new(account["private_key"]))
          status, body = Push.parse(Push.http.post(token_uri,
            form: { grant_type: "urn:ietf:params:oauth:grant-type:jwt-bearer", assertion: assertion }))
          raise "oauth #{status}: #{body['error'] || body}" unless status == 200 && body["access_token"]

          [ body["access_token"], Time.current + body.fetch("expires_in", 3600).to_i.seconds ]
        end
    end

    def deliver(device, message)
      # En FCM `data` solo acepta strings: target va como JSON y también aplanado (target_type, target_id…).
      target = message.data[:target] || {}
      data = message.data.except(:target).merge(target.transform_keys { "target_#{_1}" })
      data[:target] = target.to_json if message.data.key?(:target)
      payload = {
        message: {
          token: device.token,
          notification: { title: message.title, body: message.body },
          data: data.transform_keys(&:to_s).transform_values(&:to_s),
          android: { priority: "HIGH", notification: { sound: "default" } }
        }
      }
      url = "https://fcm.googleapis.com/v1/projects/#{ENV.fetch('FCM_PROJECT_ID')}/messages:send"
      status, body = Push.parse(Push.http.post(url, json: payload, headers: { "authorization" => "Bearer #{self.class.access_token}" }))
      return Result.sent if status == 200

      error = body["error"].is_a?(Hash) ? body["error"] : {}
      code = Array(error["details"]).filter_map { _1["errorCode"] if _1.is_a?(Hash) }.first || error["status"]
      self.class.reset! if status == 401
      return Result.invalid(code) if invalid_token?(code, error["message"])

      Result.failed("#{status} #{code} #{error['message']}".squish.presence || status)
    end

    private
      # UNREGISTERED siempre; INVALID_ARGUMENT solo si Google dice que es el token (no un payload mal formado).
      def invalid_token?(code, message)
        code == "UNREGISTERED" || (code == "INVALID_ARGUMENT" && message.to_s.match?(/registration token/i))
      end
  end
end
