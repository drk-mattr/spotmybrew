module V1
  module Superadmin
    # Analíticas del acortador (/s/<code>): solo totales por día, nunca visitantes sueltos.
    class LinksController < BaseController
      DAYS = 1..365
      TOP = 50
      BREAKDOWN = 10

      # GET /v1/superadmin/links?days=30 → { days, totals, series: [{ date, clicks, uniques, app_opens, previews }],
      # breakdown: { via, platform, country, referrer, channel, kind }, links: [top por clics en el periodo] }
      def index
        from = from_date
        stats = ShortLinkDailyStat.where(day: from..)
        counts = ShortLinkDailyCount.where(day: from..)
        per_link = stats.group(:short_link_id).order(Arel.sql("sum(clicks) DESC")).limit(TOP)
          .pluck(:short_link_id, Arel.sql("sum(clicks)"), Arel.sql("sum(uniques)"), Arel.sql("sum(app_opens)"), Arel.sql("sum(previews)"))
        links = ShortLink.includes(:user).where(id: per_link.map(&:first)).index_by(&:id)

        render json: {
          days: days,
          totals: totals(stats).merge(links: ShortLink.count, links_created: ShortLink.where(created_at: from.beginning_of_day..).count),
          series: series(stats, from),
          breakdown: breakdown(counts).merge(
            channel: top(stats.joins(:short_link).group("short_links.channel").sum(:clicks).transform_keys { _1.presence || "share" }),
            kind: top(stats.joins(:short_link).group("short_links.path").sum(:clicks)
              .each_with_object(Hash.new(0)) { |(path, n), h| h[ShortLink.new(path: path).target_kind || "other"] += n })
          ),
          links: per_link.filter_map { |id, clicks, uniques, app_opens, previews|
            links[id] && link_json(links[id]).merge(clicks: clicks.to_i, uniques: uniques.to_i, app_opens: app_opens.to_i, previews: previews.to_i)
          }
        }
      end

      # GET /v1/superadmin/links/:code?days=30 → lo mismo para un link.
      def show
        link = ShortLink.find_by!(code: params[:code].to_s)
        from = from_date
        stats = link.daily_stats.where(day: from..)
        render json: {
          days: days,
          link: link_json(link),
          totals: totals(stats),
          series: series(stats, from),
          breakdown: breakdown(link.daily_counts.where(day: from..))
        }
      end

      private
        def days
          params.fetch(:days, 30).to_i.clamp(DAYS)
        end

        def from_date
          (days - 1).days.ago.to_date
        end

        def totals(stats)
          sums = stats.pick(Arel.sql("sum(clicks)"), Arel.sql("sum(uniques)"), Arel.sql("sum(app_opens)"), Arel.sql("sum(previews)"))
          %i[clicks uniques app_opens previews].zip(sums.map(&:to_i)).to_h
        end

        def series(stats, from)
          rows = stats.group(:day).pluck(:day, Arel.sql("sum(clicks)"), Arel.sql("sum(uniques)"), Arel.sql("sum(app_opens)"), Arel.sql("sum(previews)"))
            .to_h { |day, *values| [ day, values.map(&:to_i) ] }
          (from..Time.current.to_date).map do |date|
            clicks, uniques, app_opens, previews = rows.fetch(date, [ 0, 0, 0, 0 ])
            { date: date.iso8601, clicks: clicks, uniques: uniques, app_opens: app_opens, previews: previews }
          end
        end

        def breakdown(counts)
          grouped = counts.group(:dimension, :value).sum(:clicks)
          ShortLinkDailyCount::DIMENSIONS.to_h do |dimension|
            [ dimension.to_sym, top(grouped.select { |(d, _), _| d == dimension }.transform_keys(&:last)) ]
          end
        end

        def top(hash)
          hash.sort_by { |value, clicks| [ -clicks, value.to_s ] }.first(BREAKDOWN).map { |value, clicks| { value: value, clicks: clicks.to_i } }
        end

        def link_json(link)
          { code: link.code, url: link.url, path: link.path, kind: link.target_kind, channel: link.channel.presence,
            user: mini_user(link.user), clicks_total: link.clicks_count, last_clicked_at: link.last_clicked_at,
            created_at: link.created_at }
        end
    end
  end
end
