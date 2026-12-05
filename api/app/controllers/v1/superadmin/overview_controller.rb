module V1
  module Superadmin
    class OverviewController < BaseController
      DAYS = 1..365
      TOP = 10

      # GET /v1/superadmin/overview?days=30 → { totals, series: [{ date, signups, … }], top_cities,
      # top_countries, top_places, top_users }. Días en la zona horaria de la app (America/Tijuana).
      def show
        days = params.fetch(:days, 30).to_i.clamp(DAYS)
        from = (days - 1).days.ago.beginning_of_day
        render json: {
          days: days,
          totals: totals,
          series: series(from),
          top_cities: top_cities,
          top_countries: top_countries,
          top_places: Cafe.where(checkins_count: 1..).order(checkins_count: :desc, id: :asc).limit(TOP)
            .map { { id: _1.id, name: _1.name, kind: _1.kind, city_name: _1.city_name, country_code: _1.country_code,
                     checkins_count: _1.checkins_count, rating_avg: _1.rating_avg&.to_f } },
          top_users: User.where(checkins_count: 1..).order(checkins_count: :desc, id: :asc).limit(TOP)
            .map { { id: _1.id, username: _1.username, display_name: _1.display_name, checkins_count: _1.checkins_count,
                     cafes_count: _1.cafes_count, banned: _1.banned? } }
        }
      end

      private
        def totals
          devices = Device.group(:platform).count
          push = PushDelivery.where(created_at: 24.hours.ago..).group(:status).count
          {
            users: User.count,
            banned_users: User.banned.count,
            admins: User.where(admin: true).count,
            active_7d: Session.where(last_used_at: 7.days.ago..).distinct.count(:user_id),
            active_30d: Session.where(last_used_at: 30.days.ago..).distinct.count(:user_id),
            checkins: Checkin.count,
            comments: Comment.count,
            reposts: Repost.count,
            likes: Like.count,
            follows: Follow.count,
            cafes: Cafe.count,
            drinks: Drink.count,
            photos: ActiveStorage::Attachment.where(record_type: "Checkin", name: "photo").count,
            devices: { ios: devices.fetch("ios", 0), android: devices.fetch("android", 0) },
            push_24h: PushDelivery::STATUSES.index_with { push.fetch(_1, 0) },
            open_reports: Report.where(reviewed_at: nil).count,
            pending_claims: CafeClaim.pending.count,
            # Chat y stories (v7): solo conteos, nunca contenido.
            conversations: Conversation.count,
            groups: Conversation.where(kind: "group").count,
            messages: Message.where.not(kind: "system").count,
            stories_live: Story.live.count,
            stories: StoryDailyStat.sum(:stories),
            story_views: StoryDailyStat.sum(:views)
          }
        end

        # Una fila por día (también los días en 0).
        def series(from)
          counts = {
            signups: daily(User, from),
            checkins: daily(Checkin, from),
            comments: daily(Comment, from),
            reposts: daily(Repost, from),
            likes: daily(Like, from),
            places_added: daily(Cafe, from),
            active_users: active_users(from),
            messages: daily(Message.where.not(kind: "system"), from),
            conversations: daily(Conversation, from),
            stories: story_stats(from, :stories),
            story_views: story_stats(from, :views)
          }
          (from.to_date..Time.current.to_date).map do |date|
            { date: date.iso8601 }.merge(counts.transform_values { _1.fetch(date, 0) })
          end
        end

        # Fecha local de `column` (guardada en UTC) truncada al día.
        def day_sql(column)
          zone = ActiveRecord::Base.connection.quote(Time.zone.tzinfo.name)
          "((#{column} AT TIME ZONE 'UTC') AT TIME ZONE #{zone})::date"
        end

        def story_stats(from, column)
          StoryDailyStat.where(day: from.to_date..).pluck(:day, column).to_h
        end

        def daily(model, from)
          column = "#{model.table_name}.created_at"
          model.where(created_at: from..).group(Arel.sql(day_sql(column))).count.transform_keys(&:to_date)
        end

        # Usuarios distintos por día que hicieron algo: entrar, calificar, dar like, comentar, repostear, seguir,
        # escribir en el chat o publicar una story.
        def active_users(from)
          sources = { "checkins" => "user_id", "likes" => "user_id", "comments" => "user_id", "reposts" => "user_id",
                      "follows" => "follower_id", "sessions" => "user_id", "messages" => "user_id", "stories" => "user_id" }
          union = sources.map { |table, user_column|
            ActiveRecord::Base.sanitize_sql_array([ "SELECT #{user_column} AS user_id, created_at FROM #{table} WHERE created_at >= ?", from ])
          }.join(" UNION ALL ")
          sql = "SELECT #{day_sql('activity.created_at')} AS day, count(DISTINCT activity.user_id) FROM (#{union}) AS activity GROUP BY 1"
          ActiveRecord::Base.connection.select_rows(sql).to_h { |day, count| [ day.to_date, count.to_i ] }
        end

        def top_cities
          Checkin.by_active_users.joins(:cafe).where.not(cafes: { city_name: nil })
            .group("cafes.city_name", "cafes.country_code").order(Arel.sql("count(*) DESC")).limit(TOP).count
            .map { |(city_name, country_code), count| { city_name: city_name, country_code: country_code, checkins: count } }
        end

        def top_countries
          Checkin.by_active_users.joins(:cafe).where.not(cafes: { country_code: nil })
            .group("cafes.country_code").order(Arel.sql("count(*) DESC")).limit(TOP).count
            .map { |country_code, count| { country_code: country_code, checkins: count } }
        end
    end
  end
end
