module V1
  class UsersController < ApplicationController
    SEARCH_LIMIT = 20
    SEARCH_MAX = 50
    LIST_PAGE_SIZE = 30

    allow_public_access only: %i[show checkins search]
    public_rate_limit to: 300, only: %i[show checkins]
    public_rate_limit to: 120, only: :search
    rate_limit to: 120, within: 1.minute, only: %i[followers following], by: -> { Current.user&.id || request.remote_ip },
      with: -> { render json: { error: I18n.t("api.too_many_requests") }, status: :too_many_requests }

    # GET /v1/users/:username
    # Siempre 200 (también privada): `locked: true` si no puedes ver su contenido.
    def show
      user = find_user
      render json: ApiJson.user(user, viewer: current_user).merge(locked: !user.content_visible_to?(current_user))
    end

    # GET /v1/users/:username/stories (con sesión) → { items: [story] } sus stories vivas, de la más vieja a la
    # más nueva. 404 si hay bloqueo en cualquier dirección o está suspendido; 403 si es privada y no la sigues.
    def stories
      user = User.without_blocks_with(current_user).find_by!(username: params[:username].to_s.downcase)
      return render_private_account unless user.content_visible_to?(current_user)
      stories = Story.visible_to(current_user).where(user: user).with_includes.order(:created_at, :id).to_a
      viewed = StoryView.where(user_id: current_user.id, story_id: stories.map(&:id)).pluck(:story_id).to_set
      render json: { items: stories.map { ApiJson.story(_1, viewer: current_user, viewed_ids: viewed) } }
    end

    # GET /v1/users/:username/checkins?cursor= — sus check-ins y sus reposts mezclados por fecha del evento
    # (los reposts traen `reposted_by`), con `next_cursor`. Compatibilidad: con `before=<id>` (apps ≤ 1.2) es
    # la lista anterior (solo sus check-ins, por id); `next_before` sale en las dos.
    # 403 si es privada y no la sigues. Los reposts de check-ins de cuentas que no puedes ver no salen.
    def checkins
      user = find_user
      return render_private_account unless user.content_visible_to?(current_user)
      return render_checkins_page(user.checkins.visible_to(current_user).with_includes) if params[:before].present?
      return render(json: { items: [], next_cursor: nil, next_before: nil }) if current_user && Block.where(blocker: current_user, blocked: user).exists?

      own = user.checkins.select(EventFeed.select_sql(checkin_id: "checkins.id", event_at: "checkins.created_at", reason: "own"))
      reposts = user.reposts.joins(:checkin).where(checkins: { user_id: User.content_visible_to(current_user).select(:id) })
        .select(EventFeed.select_sql(checkin_id: "reposts.checkin_id", event_at: "reposts.created_at", reason: "repost",
          reposter_id: "reposts.user_id", repost_id: "reposts.id"))
      feed = EventFeed.new([ own, reposts ], cursor: params[:cursor], viewer: current_user)
      last_own = feed.items.reverse.find { _1.reposted_by.nil? }
      render json: {
        items: feed.as_json_items.each { _1.delete(:feed_reason) },
        next_cursor: feed.next_cursor,
        next_before: feed.next_cursor && last_own&.checkin&.id
      }
    end

    # GET /v1/users/search?q=&limit=20 — username o nombre que contenga q (sin acentos ni mayúsculas).
    # Primero los que tienen un username que empieza con q, luego los que tienen más seguidores.
    def search
      phrase = Drink.normalize_name(params[:q]).delete_prefix("@").strip
      return render(json: { items: [] }) if phrase.empty?

      limit = params.fetch(:limit, SEARCH_LIMIT).to_i.clamp(1, SEARCH_MAX)
      prefix = User.sanitize_sql_array([ "CASE WHEN users.username LIKE ? THEN 0 ELSE 1 END", "#{User.sanitize_sql_like(phrase)}%" ])
      followers = "(SELECT count(*) FROM follows WHERE follows.followed_id = users.id)"
      users = User.matching(phrase).where.not(username: nil).without_blocks_with(current_user)
        .includes(avatar_attachment: :blob)
        .order(Arel.sql("#{prefix} ASC, #{followers} DESC, users.username ASC"))
        .limit(limit).to_a
      render json: { items: ApiJson.users(users, viewer: current_user) }
    end

    # GET /v1/users/:username/followers?q=&before=<follow_id> — 403 si es privada y no la sigues.
    def followers
      return render_private_account unless find_user.content_visible_to?(current_user)

      render_follow_list(Follow.where(followed_id: find_user.id), :follower)
    end

    # GET /v1/users/:username/following?q=&before=<follow_id> — 403 si es privada y no la sigues.
    def following
      return render_private_account unless find_user.content_visible_to?(current_user)

      render_follow_list(Follow.where(follower_id: find_user.id), :followed)
    end

    private
      # Los usuarios suspendidos no existen para nadie salvo para los admins.
      def find_user
        @user ||= begin
          user = User.find_by!(username: params[:username].to_s.downcase.delete_prefix("@"))
          raise ActiveRecord::RecordNotFound if user.banned? && !current_user&.admin?

          user
        end
      end

      # Más recientes primero, de 30 en 30 por id del follow. Sin usuarios con bloqueo de por medio.
      def render_follow_list(scope, side)
        people = User.without_blocks_with(current_user)
        people = people.matching(params[:q]) if params[:q].present?
        scope = scope.where("#{side}_id": people.select(:id))
        scope = scope.where(id: ...params[:before].to_i) if params[:before].present?
        follows = scope.includes(side => { avatar_attachment: :blob }).order(id: :desc).limit(LIST_PAGE_SIZE).to_a

        users = ApiJson.users(follows.map(&side), viewer: current_user)
        render json: {
          items: follows.zip(users).map { |follow, user| user.merge(follow_id: follow.id) },
          next_before: follows.size == LIST_PAGE_SIZE ? follows.last.id : nil
        }
      end
  end
end
