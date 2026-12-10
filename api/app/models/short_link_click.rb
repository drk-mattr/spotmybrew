# Registra un clic en un link corto. Solo suma a los totales del día (clics, únicos, aperturas en la app,
# vistas previas de bots) y al desglose por via / plataforma / país / dominio de origen. No guarda la IP.
class ShortLinkClick
  # Los que piden el link para pintar la vista previa (WhatsApp, iMessage, Slack…) y otros robots.
  BOT_UA = /bot|crawl|spider|preview|facebookexternalhit|whatsapp|telegram|slack|discord|skype|embedly|
            quora|pinterest|vkshare|curl|wget|python-requests|httpclient|go-http-client|headless/ix
  PLATFORMS = %w[ios android desktop].freeze
  PURGE_CHANCE = 0.02

  attr_reader :link, :via, :platform, :country, :referrer, :ip, :user_agent

  # via: "app" (lo abrió la app con el link) o "web". platform: la que manda la app; en web sale del navegador.
  def initialize(link, via:, ip:, user_agent:, country: nil, referrer: nil, platform: nil)
    @link = link
    @via = via.to_s == "app" ? "app" : "web"
    @ip = ip.to_s
    @user_agent = user_agent.to_s.first(500)
    @platform = platform.to_s.presence_in(PLATFORMS) || platform_from_ua
    @country = country.to_s.upcase.then { _1.match?(/\A[A-Z]{2}\z/) && !_1.in?(%w[XX T1]) ? _1 : nil }
    @referrer = referrer_host(referrer)
  end

  def bot?
    via == "web" && (user_agent.blank? || user_agent.match?(BOT_UA))
  end

  def record!
    day = Time.current.to_date
    if bot?
      bump_stats(day, previews: 1)
      return :preview
    end

    ShortLink.transaction do
      unique = first_visit_today?(day)
      bump_stats(day, clicks: 1, uniques: unique ? 1 : 0, app_opens: via == "app" ? 1 : 0)
      { "via" => via, "platform" => platform, "country" => country, "referrer" => referrer }.each do |dimension, value|
        bump_count(day, dimension, value) if value
      end
      ShortLink.where(id: link.id).update_all([ "clicks_count = clicks_count + 1, last_clicked_at = ?", Time.current ])
    end
    ShortLinkVisitor.purge_old! if rand < PURGE_CHANCE
    :click
  end

  private
    def platform_from_ua
      case user_agent
      when /iPhone|iPad|iPod/i then "ios"
      when /Android/i then "android"
      else "desktop"
      end
    end

    # Solo el dominio ("instagram.com"); sin referrer (WhatsApp, apps, escribirlo a mano) → "direct".
    def referrer_host(value)
      return "direct" if value.blank?
      host = URI.parse(value.to_s).host.to_s.downcase.delete_prefix("www.")
      host = "direct" if host.empty? || host.match?(ShortLink::OWN_HOSTS)
      host.first(60)
    rescue URI::InvalidURIError
      "direct"
    end

    def first_visit_today?(day)
      key = "#{Rails.application.secret_key_base}|short_link_visitor|#{day.iso8601}"
      digest = OpenSSL::HMAC.base64digest("SHA256", key, "#{link.id}|#{ip}|#{user_agent}").first(32)
      result = ShortLinkVisitor.insert({ short_link_id: link.id, day: day, digest: digest },
        unique_by: :index_short_link_visitors_unique, returning: :id)
      result.rows.any?
    end

    def bump_stats(day, **counts)
      columns = counts.keys.map(&:to_s)
      updates = columns.map { "#{_1} = short_link_daily_stats.#{_1} + EXCLUDED.#{_1}" }.join(", ")
      sql = ShortLinkDailyStat.sanitize_sql_array([ <<~SQL, link.id, day, *counts.values ])
        INSERT INTO short_link_daily_stats (short_link_id, day, #{columns.join(', ')})
        VALUES (?, ?, #{([ '?' ] * columns.size).join(', ')})
        ON CONFLICT (short_link_id, day) DO UPDATE SET #{updates}
      SQL
      ShortLinkDailyStat.connection.execute(sql)
    end

    def bump_count(day, dimension, value)
      sql = ShortLinkDailyCount.sanitize_sql_array([ <<~SQL, link.id, day, dimension, value ])
        INSERT INTO short_link_daily_counts (short_link_id, day, dimension, value, clicks) VALUES (?, ?, ?, ?, 1)
        ON CONFLICT (short_link_id, day, dimension, value) DO UPDATE SET clicks = short_link_daily_counts.clicks + 1
      SQL
      ShortLinkDailyCount.connection.execute(sql)
    end
end
