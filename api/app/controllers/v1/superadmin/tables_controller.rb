module V1
  module Superadmin
    # Tablas del superadmin: GET /v1/superadmin/:table?q=&sort=&before= y el detalle de un usuario.
    # sort=newest (default) pagina por id (`before` = id); cualquier otro sort pagina por posición
    # (`before` = el `next_before` opaco que regresó la página anterior, p. ej. "o50").
    class TablesController < BaseController
      DETAIL_LIMIT = 50

      # GET /v1/superadmin/:table
      def index
        table = TABLES[params[:table]]
        return render(json: { error: I18n.t("api.not_found") }, status: :not_found) unless table

        scope = instance_exec(&table[:scope])
        scope = instance_exec(scope, like_param, &table[:search]) if params[:q].present?
        records, next_before = page(scope, table)
        render json: { items: instance_exec(records, &table[:json]), next_before: next_before, sorts: [ "newest", "oldest", *table.fetch(:sorts, {}).keys ] }
      end

      # GET /v1/superadmin/users/:id — perfil + devices, sesiones, check-ins, comentarios, reportes y acciones.
      def user
        user = User.find(params[:id])
        render json: {
          user: users_json([ user ]).first,
          devices: user.devices.order(id: :desc).map { device_json(_1) },
          sessions: user.sessions.order(id: :desc).map { session_json(_1) },
          checkins: checkins_json(user.checkins.with_includes.order(id: :desc).limit(DETAIL_LIMIT).to_a),
          comments: user.comments.includes(:user).order(id: :desc).limit(DETAIL_LIMIT).map { comment_json(_1) },
          reposts: user.reposts.order(id: :desc).limit(DETAIL_LIMIT).map { { id: _1.id, checkin_id: _1.checkin_id, created_at: _1.created_at.iso8601 } },
          reports_made: user.reports.order(id: :desc).limit(DETAIL_LIMIT).map { report_json(_1) },
          reports_received: reports_received(user).map { report_json(_1) },
          admin_actions: AdminAction.where(target_type: "User", target_id: user.id).or(AdminAction.where(admin_id: user.id))
            .includes(:admin).order(id: :desc).limit(DETAIL_LIMIT).map { admin_action_json(_1) }
        }
      end

      TABLES = {
        "users" => {
          scope: -> { User.includes(avatar_attachment: :blob) },
          search: ->(s, q) { s.where("users.username ILIKE :q OR users.display_name ILIKE :q OR users.email ILIKE :q", q: q) },
          sorts: { "checkins" => "users.checkins_count", "cafes" => "users.cafes_count" },
          json: ->(records) { users_json(records) }
        },
        "checkins" => {
          scope: -> { Checkin.with_includes },
          search: ->(s, q) {
            s.where("checkins.drink ILIKE :q OR checkins.note ILIKE :q", q: q)
              .or(s.where(user_id: users_matching(q))).or(s.where(cafe_id: Cafe.where("name ILIKE ?", q).select(:id)))
          },
          sorts: { "rating" => "checkins.rating", "likes" => "checkins.likes_count", "comments" => "checkins.comments_count",
                   "reposts" => "checkins.reposts_count" },
          json: ->(records) { checkins_json(records) }
        },
        "comments" => {
          scope: -> { Comment.includes(:user) },
          search: ->(s, q) { s.where("comments.body ILIKE ?", q).or(s.where(user_id: users_matching(q))) },
          json: ->(records) { records.map { comment_json(_1) } }
        },
        "reposts" => {
          scope: -> { Repost.includes(:user, checkin: :user) },
          search: ->(s, q) { s.where(user_id: users_matching(q)) },
          json: ->(records) {
            records.map { { id: _1.id, created_at: _1.created_at.iso8601, user: mini_user(_1.user), checkin_id: _1.checkin_id, checkin_user: mini_user(_1.checkin.user) } }
          }
        },
        "likes" => {
          scope: -> { Like.includes(:user, checkin: :user) },
          search: ->(s, q) { s.where(user_id: users_matching(q)) },
          json: ->(records) {
            records.map { { id: _1.id, created_at: _1.created_at.iso8601, user: mini_user(_1.user), checkin_id: _1.checkin_id, checkin_user: mini_user(_1.checkin.user) } }
          }
        },
        "follows" => {
          scope: -> { Follow.includes(:follower, :followed) },
          search: ->(s, q) { s.where(follower_id: users_matching(q)).or(s.where(followed_id: users_matching(q))) },
          json: ->(records) {
            records.map { { id: _1.id, created_at: _1.created_at.iso8601, follower: mini_user(_1.follower), followed: mini_user(_1.followed) } }
          }
        },
        "cafes" => {
          scope: -> { Cafe.all },
          search: ->(s, q) { s.where("cafes.name ILIKE :q OR cafes.address ILIKE :q OR cafes.city_name ILIKE :q OR cafes.google_place_id = :raw", q: q, raw: params[:q].to_s.strip) },
          sorts: { "checkins" => "cafes.checkins_count", "rating" => "cafes.rating_avg", "score" => "cafes.score" },
          json: ->(records) { records.map { _1.attributes.merge("lat" => _1.lat.to_f, "lng" => _1.lng.to_f) } }
        },
        "drinks" => {
          scope: -> { Drink.includes(:cafe) },
          search: ->(s, q) { s.where("drinks.name ILIKE ?", q) },
          sorts: { "checkins" => "drinks.checkins_count", "rating" => "drinks.rating_avg" },
          json: ->(records) { records.map { _1.attributes.merge("cafe" => { id: _1.cafe.id, name: _1.cafe.name }) } }
        },
        "claims" => {
          scope: -> { CafeClaim.includes(:cafe, user: { avatar_attachment: :blob }) },
          search: ->(s, q) {
            s.where("cafe_claims.status ILIKE ?", q).or(s.where(user_id: users_matching(q)))
              .or(s.where(cafe_id: Cafe.where("name ILIKE ?", q).select(:id)))
          },
          json: ->(records) { records.map { ApiJson.claim(_1, admin: true) } }
        },
        "reports" => {
          scope: -> { Report.includes(:reporter) },
          search: ->(s, q) { s.where("reports.reason ILIKE :q OR reports.target_type ILIKE :q OR reports.details ILIKE :q", q: q) },
          json: ->(records) { records.map { report_json(_1) } }
        },
        "admin_actions" => {
          scope: -> { AdminAction.includes(:admin) },
          search: ->(s, q) { s.where("admin_actions.action ILIKE :q OR admin_actions.target_type ILIKE :q", q: q).or(s.where(admin_id: users_matching(q))) },
          json: ->(records) { records.map { admin_action_json(_1) } }
        },
        "devices" => {
          scope: -> { Device.includes(:user) },
          search: ->(s, q) { s.where("devices.platform ILIKE :q OR devices.app_version ILIKE :q", q: q).or(s.where(user_id: users_matching(q))) },
          json: ->(records) { records.map { device_json(_1).merge(user: mini_user(_1.user)) } }
        },
        "push_deliveries" => {
          scope: -> { PushDelivery.includes(:user) },
          search: ->(s, q) {
            s.where("push_deliveries.status ILIKE :q OR push_deliveries.platform ILIKE :q OR push_deliveries.error ILIKE :q", q: q)
              .or(s.where(user_id: users_matching(q)))
          },
          json: ->(records) { records.map { _1.attributes.merge("user" => mini_user(_1.user)) } }
        },
        "notifications" => {
          scope: -> { Notification.includes(:recipient, :actor) },
          search: ->(s, q) { s.where("notifications.kind ILIKE ?", q).or(s.where(recipient_id: users_matching(q))).or(s.where(actor_id: users_matching(q))) },
          json: ->(records) {
            records.map { _1.attributes.except("recipient_id", "actor_id").merge("recipient" => mini_user(_1.recipient), "actor" => mini_user(_1.actor)) }
          }
        },
        # Chat: solo metadatos y conteos, nunca títulos ni contenido de mensajes.
        "conversations" => {
          scope: -> { Conversation.includes(:created_by) },
          search: ->(s, q) { s.where("conversations.kind ILIKE ?", q).or(s.where(id: ConversationMember.where(user_id: users_matching(q)).select(:conversation_id))) },
          json: ->(records) { conversations_json(records) }
        },
        # Stories (vivas y archivadas): metadatos; la media solo si está reportada.
        "stories" => {
          scope: -> { Story.includes(:user, :cafe) },
          search: ->(s, q) { s.where("stories.media_type ILIKE :q OR stories.caption ILIKE :q OR stories.drink ILIKE :q", q: q).or(s.where(user_id: users_matching(q))) },
          sorts: { "views" => "stories.views_count" },
          json: ->(records) { stories_json(records) }
        },
        # Destacadas (v8): usuario, título y cuántas stories tiene. Se borran con DELETE /v1/admin/highlights/:id.
        "highlights" => {
          scope: -> { Highlight.includes(:user) },
          search: ->(s, q) { s.where("highlights.title ILIKE ?", q).or(s.where(user_id: users_matching(q))) },
          json: ->(records) { highlights_json(records) }
        },
        "sessions" => {
          scope: -> { Session.includes(:user) },
          search: ->(s, q) { s.where("sessions.device_name ILIKE ?", q).or(s.where(user_id: users_matching(q))) },
          sorts: { "last_used" => "sessions.last_used_at" },
          json: ->(records) { records.map { session_json(_1).merge(user: mini_user(_1.user)) } }
        }
      }.freeze

      private
        def like_param
          "%#{ActiveRecord::Base.sanitize_sql_like(params[:q].to_s.strip.delete_prefix('@'))}%"
        end

        def users_matching(q)
          User.where("users.username ILIKE :q OR users.display_name ILIKE :q OR users.email ILIKE :q", q: q).select(:id)
        end

        # [records, next_before]
        def page(scope, table)
          sort = params[:sort].to_s
          column = table.fetch(:sorts, {})[sort]
          if column || sort == "oldest"
            offset = params[:before].to_s.delete_prefix("o").to_i.clamp(0, 1_000_000)
            order = column ? Arel.sql("#{column} DESC NULLS LAST, #{scope.table_name}.id DESC") : { id: :asc }
            records = scope.reorder(order).offset(offset).limit(PAGE_SIZE).to_a
            [ records, records.size == PAGE_SIZE ? "o#{offset + PAGE_SIZE}" : nil ]
          else
            scope = scope.where(scope.arel_table[:id].lt(params[:before].to_i)) if params[:before].present?
            records = scope.reorder(id: :desc).limit(PAGE_SIZE).to_a
            [ records, records.size == PAGE_SIZE ? records.last.id : nil ]
          end
        end

        # Usuario completo para el superadmin: público + email, admin, banned_at, created_at, locale,
        # comments_enabled, superadmin, last_seen (última sesión usada) y sus devices por plataforma.
        def users_json(users)
          ids = users.map(&:id)
          last_seen = Session.where(user_id: ids).group(:user_id).maximum(:last_used_at)
          devices = Device.where(user_id: ids).group(:user_id, :platform).count
          following = Follow.where(follower_id: ids).group(:follower_id).count
          followers = Follow.where(followed_id: ids).group(:followed_id).count
          users.map do |user|
            ApiJson.admin_user(user, following_count: following.fetch(user.id, 0), followers_count: followers.fetch(user.id, 0))
              .merge(superadmin: user.superadmin?, locale: user.locale, comments_enabled: user.comments_enabled,
                push: user.push_preferences, last_seen: last_seen[user.id]&.iso8601, updated_at: user.updated_at.iso8601,
                devices: Device::PLATFORMS.index_with { devices.fetch([ user.id, _1 ], 0) })
          end
        end

        def conversations_json(conversations)
          ids = conversations.map(&:id)
          members = ConversationMember.active.where(conversation_id: ids).group(:conversation_id).count
          messages = Message.where(conversation_id: ids).where.not(kind: "system").group(:conversation_id).count
          conversations.map do |conversation|
            { id: conversation.id, kind: conversation.kind, members_count: members.fetch(conversation.id, 0),
              messages_count: messages.fetch(conversation.id, 0), created_by: mini_user(conversation.created_by),
              created_at: conversation.created_at.iso8601, last_message_at: conversation.last_message_at&.iso8601 }
          end
        end

        def stories_json(stories)
          reported = Report.where(target_type: "Story", target_id: stories.map(&:id)).group(:target_id).count
          ActiveRecord::Associations::Preloader.new(records: stories.select { reported.key?(_1.id) },
            associations: [ { media_attachment: :blob }, { poster_attachment: :blob } ]).call
          stories.map do |story|
            json = { id: story.id, user: mini_user(story.user), media_type: story.media_type, duration_ms: story.duration_ms,
                     caption: story.caption, drink: story.drink, cafe: story.cafe && { id: story.cafe.id, name: story.cafe.name },
                     views_count: story.views_count, reports_count: reported.fetch(story.id, 0), live: story.live?, expired: !story.live?,
                     created_at: story.created_at.iso8601, expires_at: story.expires_at.iso8601 }
            json.merge!(ApiJson.story(story, viewer: nil, admin: true).slice(:media_url, :poster_url)) if reported.key?(story.id)
            json
          end
        end

        def highlights_json(highlights)
          counts = HighlightItem.where(highlight_id: highlights.map(&:id)).group(:highlight_id).count
          highlights.map do |highlight|
            { id: highlight.id, user: mini_user(highlight.user), title: highlight.title, stories_count: counts.fetch(highlight.id, 0),
              cover_story_id: highlight.cover_story_id, position: highlight.position,
              created_at: highlight.created_at.iso8601, updated_at: highlight.updated_at.iso8601 }
          end
        end

        def checkins_json(checkins)
          checkins.map { ApiJson.checkin(_1).merge(user_id: _1.user_id, cafe_id: _1.cafe_id, user_banned: _1.user.banned?, updated_at: _1.updated_at.iso8601) }
        end

        def comment_json(comment)
          ApiJson.comment(comment).merge(checkin_id: comment.checkin_id, user: mini_user(comment.user))
        end

        def report_json(report)
          report.attributes.except("reporter_id").merge("reporter" => mini_user(report.reporter))
        end

        def admin_action_json(action)
          action.attributes.except("admin_id").merge("admin" => mini_user(action.admin))
        end

        # El token completo no se muestra: basta el inicio para reconocerlo.
        def device_json(device)
          device.attributes.except("token").merge("token" => "#{device.token.first(12)}…")
        end

        def session_json(session)
          session.attributes.except("token_digest")
        end

        def reports_received(user)
          Report.where(target: user)
            .or(Report.where(target_type: "Checkin", target_id: user.checkins.select(:id)))
            .or(Report.where(target_type: "Comment", target_id: user.comments.select(:id)))
            .or(Report.where(target_type: "Message", target_id: user.messages.select(:id)))
            .or(Report.where(target_type: "Story", target_id: user.stories.select(:id)))
            .includes(:reporter).order(id: :desc).limit(DETAIL_LIMIT)
        end
    end
  end
end
