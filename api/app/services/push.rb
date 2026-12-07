# Envío de push a un dispositivo (APNs en iOS, FCM en Android). Nunca truena: cualquier problema queda en
# push_deliveries (status failed/skipped) y en el log. Si faltan las ENV de una plataforma, no se envía y se
# avisa una sola vez en el log. Un token inválido borra el dispositivo.
module Push
  # `data` = { notification_id, kind, target } para abrir la pantalla correcta al tocar el push.
  Message = Data.define(:title, :body, :badge, :data)
  # status: :sent | :failed | :invalid (token que ya no sirve: se borra el dispositivo).
  Result = Data.define(:status, :error) do
    def self.sent = new(status: :sent, error: nil)
    def self.failed(error) = new(status: :failed, error: error.to_s)
    def self.invalid(error) = new(status: :invalid, error: error.to_s)
  end

  TIMEOUT = 10 # segundos por request

  mattr_accessor :warned, default: Set.new

  module_function

  def sender_for(platform)
    { "ios" => Push::Apns, "android" => Push::Fcm }.fetch(platform)
  end

  # Envía `message` a `device` y lo anota en push_deliveries. Regresa el PushDelivery.
  # `kind` queda en la bitácora (el del aviso, o "message" para el chat).
  def deliver(device, message, notification: nil, kind: notification&.kind)
    sender = sender_for(device.platform)
    unless sender.configured?
      warn_once(device.platform, "faltan #{sender.missing_env.join(', ')}")
      return record(device, notification, "skipped", "not_configured", kind)
    end

    result = sender.new.deliver(device, message)
    if result.status == :invalid
      delivery = record(device, notification, "failed", "invalid_token: #{result.error}", kind)
      device.destroy
      delivery
    else
      record(device, notification, result.status.to_s, result.error, kind)
    end
  rescue StandardError => e
    Rails.logger.warn("[push] #{device.platform} falló: #{e.class}: #{e.message}")
    record(device, notification, "failed", "#{e.class}: #{e.message}", kind)
  end

  def record(device, notification, status, error, kind = notification&.kind)
    delivery = PushDelivery.create!(notification_id: notification&.id, device_id: device.id, user_id: device.user_id,
      platform: device.platform, status: status, error: error&.truncate(500), kind: kind)
    PushDelivery.cleanup_old!
    delivery
  end

  def warn_once(platform, reason)
    return if warned.include?(platform)

    warned << platform
    Rails.logger.warn("[push] #{platform}: no se envían push (#{reason}).")
  end

  def base64url(data)
    Base64.urlsafe_encode64(data, padding: false)
  end

  # JWT firmado con ES256 (APNs) o RS256 (Google). Sin gem: OpenSSL basta.
  def jwt(payload, key, header = {})
    alg = key.is_a?(OpenSSL::PKey::EC) ? "ES256" : "RS256"
    input = [ { alg: alg, typ: "JWT" }.merge(header), payload ].map { base64url(_1.to_json) }.join(".")
    signature = key.sign(OpenSSL::Digest.new("SHA256"), input)
    # ES256 en JWT es r||s (32 bytes cada uno), no el DER que regresa OpenSSL.
    if alg == "ES256"
      signature = OpenSSL::ASN1.decode(signature).value.map { _1.value.to_s(2).rjust(32, "\x00".b) }.join
    end
    "#{input}.#{base64url(signature)}"
  end

  def http
    HTTPX.with(timeout: { request_timeout: TIMEOUT, connect_timeout: 5 })
  end

  # Respuesta de HTTPX → [status, body (Hash o {})]; en error de red levanta para que deliver lo anote.
  def parse(response)
    raise response.error if response.is_a?(HTTPX::ErrorResponse)

    body = response.body.to_s
    [ response.status, body.empty? ? {} : (JSON.parse(body) rescue { "raw" => body.first(200) }) ]
  end
end
