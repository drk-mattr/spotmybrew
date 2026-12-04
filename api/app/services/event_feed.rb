# Feed por eventos (check-in o repost) ordenado por fecha del evento, con cursor opaco. Lo arma una lista de
# "ramas" SQL que regresan (checkin_id, event_at, reason, reposter_id, repost_id); cada check-in debe salir en
# una sola rama (las ramas se excluyen entre sí), así el cursor (event_at, checkin_id) nunca repite ni salta.
class EventFeed
  PAGE_SIZE = 20
  # Índice = fuerza (own es la más fuerte).
  REASONS = %w[own friend following repost nearby].freeze
  COLUMNS = %w[checkin_id event_at reason reposter_id repost_id].freeze
  CURSOR_TIME = /\A\d{4}-\d\d-\d\d \d\d:\d\d:\d\d(\.\d{1,6})?\z/

  Item = Data.define(:checkin, :reason, :reposted_by, :repost_id) do
    def feed_id = repost_id ? "r#{repost_id}" : "c#{checkin.id}"
  end

  attr_reader :items, :next_cursor

  # `branches`: relaciones de Active Record con el select de COLUMNS (ver .select_sql).
  def initialize(branches, cursor: nil, viewer: nil, page_size: PAGE_SIZE)
    @branches = branches
    @viewer = viewer
    @page_size = page_size
    @cursor = self.class.decode(cursor)
    load_page
  end

  # SELECT de una rama: `reason` es el nombre (own, friend…) o un fragmento SQL que regresa su índice.
  def self.select_sql(checkin_id:, event_at:, reason:, reposter_id: "NULL::bigint", repost_id: "NULL::bigint")
    reason = REASONS.index(reason) if reason.is_a?(String) && REASONS.include?(reason)
    "#{checkin_id} AS checkin_id, #{event_at} AS event_at, #{reason} AS reason, " \
      "#{reposter_id} AS reposter_id, #{repost_id} AS repost_id"
  end

  # `event_at` llega como Time (UTC) o como el texto de Postgres; se guarda con microsegundos.
  def self.encode(event_at, checkin_id)
    event_at = event_at.utc.strftime("%Y-%m-%d %H:%M:%S.%6N") if event_at.respond_to?(:strftime)
    Base64.urlsafe_encode64("#{event_at}|#{checkin_id}", padding: false)
  end

  # [event_at (string de Postgres), checkin_id] o nil si no viene o no es válido (= primera página).
  def self.decode(cursor)
    return if cursor.blank?

    at, id = Base64.urlsafe_decode64(cursor.to_s).split("|", 2)
    [ at, Integer(id, 10) ] if at.to_s.match?(CURSOR_TIME) && id
  rescue ArgumentError
    nil
  end

  # JSON de cada item: el check-in + feed_id, feed_reason y reposted_by.
  def as_json_items
    checkins = items.map(&:checkin)
    flags = Checkin.viewer_flags(@viewer, checkins)
    items.map do |item|
      ApiJson.checkin(item.checkin, **flags).merge(
        feed_id: item.feed_id,
        feed_reason: item.reason,
        reposted_by: item.reposted_by && ApiJson.user_summary(item.reposted_by)
      )
    end
  end

  private
    def load_page
      union = @branches.map { "(#{_1.to_sql})" }.join(" UNION ALL ")
      sql = +"SELECT #{COLUMNS.map { "feed.#{_1}" }.join(', ')} FROM (#{union}) AS feed"
      binds = []
      if @cursor
        sql << " WHERE (feed.event_at, feed.checkin_id) < (CAST(? AS timestamp), ?)"
        binds.push(*@cursor)
      end
      sql << " ORDER BY feed.event_at DESC, feed.checkin_id DESC LIMIT ?"
      binds << @page_size
      rows = ActiveRecord::Base.connection.select_rows(ActiveRecord::Base.sanitize_sql_array([ sql, *binds ]))

      checkins = Checkin.with_includes.where(id: rows.map(&:first)).index_by(&:id)
      reposters = User.includes(avatar_attachment: :blob).where(id: rows.filter_map { _1[3] }).index_by(&:id)
      @items = rows.filter_map do |checkin_id, _at, reason, reposter_id, repost_id|
        checkin = checkins[checkin_id.to_i]
        next unless checkin

        Item.new(checkin: checkin, reason: REASONS[reason.to_i],
          reposted_by: reposter_id && reposters[reposter_id.to_i], repost_id: repost_id&.to_i)
      end
      last = rows.last
      @next_cursor = rows.size == @page_size ? self.class.encode(last[1], last[0]) : nil
    end
end
