# Link corto https://spotmybrew.com/s/<code> → una URL pública de la web (nunca con ids de la base):
# /cafeterias/<slug>, /cafeterias/<slug>?checkin=<public_id>, /u/<username> o /i/<username>.
# Uno por (quien lo crea, destino, canal); `channel` es por dónde se compartió (whatsapp, copy…), opcional.
class ShortLink < ApplicationRecord
  BASE_URL = ENV.fetch("SHORT_LINK_BASE_URL", "https://spotmybrew.com/s")
  CODE_ALPHABET = Checkin::PUBLIC_ID_ALPHABET
  CODE_LENGTH = 7
  CODE_FORMAT = /\A[1-9A-HJ-NP-Za-km-z]{4,12}\z/
  CHANNEL_FORMAT = /\A[a-z0-9_]{1,20}\z/
  CAFE_PATH = %r{\A/cafeterias/(?<slug>[a-z0-9]+(?:-[a-z0-9]+)*)(?:\?checkin=(?<checkin>[1-9A-HJ-NP-Za-km-z]{10}))?\z}
  USER_PATH = %r{\A/(?<kind>u|i)/(?<username>[a-z0-9_]{3,20})\z}
  OWN_HOSTS = /\A(?:www\.)?spotmybrew\.com\z/

  class InvalidTarget < StandardError; end

  belongs_to :user, optional: true
  has_many :daily_stats, class_name: "ShortLinkDailyStat", dependent: :delete_all
  has_many :daily_counts, class_name: "ShortLinkDailyCount", dependent: :delete_all
  has_many :visitors, class_name: "ShortLinkVisitor", dependent: :delete_all

  validates :code, presence: true, format: { with: CODE_FORMAT }
  validates :channel, format: { with: CHANNEL_FORMAT }, allow_blank: true
  validate :path_points_to_something

  before_validation { self.code ||= self.class.generate_code }

  def self.generate_code
    Array.new(CODE_LENGTH) { CODE_ALPHABET[SecureRandom.random_number(CODE_ALPHABET.size)] }.join
  end

  # "https://spotmybrew.com/cafeterias/x" o "/cafeterias/x" → "/cafeterias/x". Otro sitio → nil.
  def self.normalize_path(value)
    uri = URI.parse(value.to_s.strip)
    return nil if uri.host && !uri.host.downcase.match?(OWN_HOSTS)
    return nil if uri.scheme && !uri.scheme.in?(%w[http https])
    path = uri.path.to_s.sub(%r{/+\z}, "").downcase
    [ path.presence, uri.query.presence ].compact.join("?").presence
  rescue URI::InvalidURIError
    nil
  end

  # El link de `user` (nil = sin sesión) para `path` y `channel`; lo crea si no existe.
  def self.for!(user:, path:, channel: nil)
    path = normalize_path(path) or raise InvalidTarget
    channel = channel.to_s.strip.downcase
    channel = "" unless channel.match?(CHANNEL_FORMAT)
    attempts = 0
    begin
      find_by(user: user, path: path, channel: channel) || create!(user: user, path: path, channel: channel)
    rescue ActiveRecord::RecordNotUnique
      retry if (attempts += 1) < 3
      raise
    end
  end

  def url
    "#{BASE_URL}/#{code}"
  end

  # "place" | "checkin" | "profile" | "invite"
  def target_kind
    if (m = CAFE_PATH.match(path)) then m[:checkin] ? "checkin" : "place"
    elsif (m = USER_PATH.match(path)) then m[:kind] == "i" ? "invite" : "profile"
    end
  end

  private
    def path_points_to_something
      if (m = CAFE_PATH.match(path.to_s))
        cafe = Cafe.find_by(slug: m[:slug])
        ok = cafe && (m[:checkin].nil? || cafe.checkins.exists?(public_id: m[:checkin]))
      elsif (m = USER_PATH.match(path.to_s))
        ok = User.not_banned.exists?(username: m[:username])
      end
      errors.add(:path, :invalid) unless ok
    end
end
