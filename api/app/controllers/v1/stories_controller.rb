module V1
  # Stories (v7, solo móvil): duran 24 h en el rail, solo con sesión, sin bloqueados ni suspendidos. Al expirar
  # quedan en el Archivo de su autor (GET /v1/me/stories/archive) hasta que las borre.
  class StoriesController < ApplicationController
    RAIL_USERS = 50
    NEARBY_M = 50_000
    VIEWERS_PAGE = 30
    ARCHIVE_PAGE = 30

    rate_limit to: 30, within: 1.hour, only: :create, by: -> { Current.user&.id || request.remote_ip },
      with: -> { render json: { error: I18n.t("api.too_many_stories") }, status: :too_many_requests }
    rate_limit to: 60, within: 1.minute, only: :reply, by: -> { Current.user&.id || request.remote_ip },
      with: -> { render json: { error: I18n.t("api.too_many_messages") }, status: :too_many_requests }
    rescue_from Conversation::NotAllowed, with: ->(e) { render json: { error: e.message }, status: :unprocessable_entity }

    # GET /v1/stories?lat=&lng= → { items: [{ user, stories, has_unseen }] }: tú primero, luego gente que sigues
    # (no vistas primero), luego gente a ≤ 50 km (story etiquetada en un lugar cerca o autor con check-ins cerca).
    def index
      visible = Story.visible_to(current_user)
      following_ids = visible.where(user_id: current_user.active_follows.select(:followed_id)).distinct.pluck(:user_id)
      nearby_ids = nearby_user_ids(visible) - following_ids - [ current_user.id ]
      stories = visible.where(user_id: [ current_user.id, *following_ids, *nearby_ids ]).with_includes.order(:created_at, :id).to_a
      viewed = viewed_ids(stories)
      groups = stories.group_by(&:user_id).transform_values do |list|
        { user: ApiJson.user_summary(list.first.user),
          stories: list.map { ApiJson.story(_1, viewer: current_user, viewed_ids: viewed) },
          has_unseen: list.first.user_id != current_user.id && list.any? { !viewed.include?(_1.id) },
          latest: list.last.created_at }
      end
      sorted = ->(ids) { ids.filter_map { groups[_1] }.sort_by { [ _1[:has_unseen] ? 0 : 1, -_1[:latest].to_f ] } }
      items = [ groups[current_user.id], *sorted.(following_ids), *sorted.(nearby_ids) ].compact.first(RAIL_USERS)
      render json: { items: items.map { _1.except(:latest) } }
    end

    # GET /v1/stories/:id — el autor ve la suya (viva o archivada); los demás solo si está viva y la pueden ver.
    def show
      story = find_story(Story.with_includes)
      render json: ApiJson.story(story, viewer: current_user, viewed_ids: viewed_ids([ story ]))
    end

    # GET /v1/me/stories/archive?before=<id> → { items: [story], next_before }: tus stories expiradas, de la más
    # nueva a la más vieja, 30 por página. Solo tú las ves.
    def archive
      scope = current_user.stories.expired.with_includes
      scope = scope.where(id: ...params[:before].to_i) if params[:before].present?
      stories = scope.order(id: :desc).limit(ARCHIVE_PAGE).to_a
      render json: {
        items: stories.map { ApiJson.story(_1, viewer: current_user) },
        next_before: stories.size == ARCHIVE_PAGE ? stories.last.id : nil
      }
    end

    # POST /v1/stories { media: signed_id, media_type: photo|video, poster?, duration_ms?, caption?, cafe_id?, drink? }
    def create
      unless params[:media_type].to_s.in?(Story::MEDIA_TYPES)
        return render json: { error: I18n.t("api.story_media_type") }, status: :unprocessable_entity
      end

      story = current_user.stories.create!(
        media_type: params[:media_type], media: params[:media].presence, poster: params[:poster].presence,
        duration_ms: params[:duration_ms].presence&.to_i, caption: params[:caption], drink: params[:drink],
        cafe: params[:cafe_id].present? ? Cafe.find_by_param!(params[:cafe_id]) : nil
      )
      render json: ApiJson.story(story, viewer: current_user), status: :created
    end

    # DELETE /v1/stories/:id — el autor o un admin (queda en la bitácora), viva o archivada; borra su media.
    def destroy
      story = Story.find(params[:id])
      return render json: { error: I18n.t("api.cannot_delete_story") }, status: :forbidden unless story.deletable_by?(current_user)

      story.user_id == current_user.id ? story.destroy! : AdminAction.destroy_story!(current_user, story)
      head :no_content
    end

    # POST /v1/stories/:id/view — idempotente; la primera vez registra viewed_at. El autor no cuenta.
    def view
      story = Story.visible_to(current_user).find(params[:id])
      if story.user_id == current_user.id
        return render json: { viewed: true, viewed_at: nil }
      end

      view = StoryView.find_by(story: story, user: current_user) ||
        begin
          StoryView.create!(story: story, user: current_user, viewed_at: Time.current)
        rescue ActiveRecord::RecordNotUnique, ActiveRecord::RecordInvalid
          StoryView.find_by!(story: story, user: current_user)
        end
      render json: { viewed: true, viewed_at: view.viewed_at.iso8601(3) }
    end

    # GET /v1/stories/:id/viewers?before=<id> (solo el autor, también archivadas) → { items: [{ user, viewed_at }],
    # next_before, views_count }. De otra persona: viva → 403, expirada → 404.
    def viewers
      story = find_story(Story.all)
      unless story.user_id == current_user.id
        return render json: { error: I18n.t("api.story_author_only") }, status: :forbidden
      end

      scope = story.views.where(user_id: User.not_banned.select(:id)).includes(user: { avatar_attachment: :blob })
      scope = scope.where(id: ...params[:before].to_i) if params[:before].present?
      views = scope.order(id: :desc).limit(VIEWERS_PAGE).to_a
      render json: {
        items: views.map { { user: ApiJson.user_summary(_1.user), viewed_at: _1.viewed_at.iso8601(3) } },
        next_before: views.size == VIEWERS_PAGE ? views.last.id : nil,
        views_count: story.views_count
      }
    end

    # POST /v1/stories/:id/reply { body } → 201 el mensaje (kind story_reply) en el direct con el autor.
    def reply
      story = Story.visible_to(current_user).find(params[:id])
      raise Conversation::NotAllowed, I18n.t("api.cannot_reply_own_story") if story.user_id == current_user.id

      conversation = Conversation.direct_between!(current_user, story.user)
      message = conversation.post!(current_user, kind: "story_reply", story: story, body: params[:body].to_s)
      render json: ApiJson.message(Chat.preload_messages([ message ]).first, viewer: current_user), status: :created
    end

    private
      # La story :id si es tuya (viva o archivada) o si está viva y la puedes ver; si no, 404.
      def find_story(scope)
        scope.where(user_id: current_user.id).find_by(id: params[:id]) ||
          scope.merge(Story.visible_to(current_user)).find(params[:id])
      end

      def viewed_ids(stories)
        StoryView.where(user_id: current_user.id, story_id: stories.map(&:id)).pluck(:story_id).to_set
      end

      # Autores (con stories vivas) cerca de lat/lng: story etiquetada en un lugar cercano o check-ins cerca.
      def nearby_user_ids(visible)
        lat, lng = coords
        return [] unless lat

        cafes = Cafe.near(lat, lng, NEARBY_M).select(:id)
        live_ids = visible.distinct.pluck(:user_id)
        tagged = visible.where(cafe_id: cafes).distinct.pluck(:user_id)
        checked_in = Checkin.where(user_id: live_ids, cafe_id: cafes).distinct.pluck(:user_id)
        (tagged + checked_in).uniq
      end
  end
end
