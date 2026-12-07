module V1
  # Destacadas (v8, solo móvil): colecciones de stories fijas en el perfil. Todo con sesión; bloqueos y
  # suspendidos ocultan como siempre (404). Ver una story desde aquí no cuenta como vista.
  class HighlightsController < ApplicationController
    rate_limit to: 60, within: 1.minute, only: %i[create update reorder], by: -> { Current.user&.id || request.remote_ip },
      with: -> { render json: { error: I18n.t("api.too_many_requests") }, status: :too_many_requests }
    rescue_from Highlight::Invalid, with: ->(e) { render json: { error: e.message }, status: :unprocessable_entity }

    # GET /v1/users/:username/highlights → { items: [highlight] } por position. Las vacías solo las ve el autor.
    # 403 si es privada y no la sigues.
    def index
      user = User.without_blocks_with(current_user).where.not(username: nil).find_by!(username: params[:username].to_s.downcase.delete_prefix("@"))
      return render_private_account unless user.content_visible_to?(current_user)
      scope = user.highlights.ordered.includes(cover_story: [ { media_attachment: :blob }, { poster_attachment: :blob } ])
      scope = scope.where(id: HighlightItem.select(:highlight_id)) unless user.id == current_user.id
      render json: { items: ApiJson.highlights(scope.to_a) }
    end

    # GET /v1/highlights/:id → { highlight, stories: [story] } en su orden (vivas y archivadas, con `expired`).
    def show
      highlight = find_visible
      ids = highlight.items.pluck(:story_id)
      stories = Story.with_includes.where(id: ids).index_by(&:id).values_at(*ids).compact
      render json: { highlight: ApiJson.highlight(highlight, stories_count: stories.size),
                     stories: stories.map { ApiJson.story(_1, viewer: current_user) } }
    end

    # POST /v1/highlights { title, story_ids: [..], cover_story_id? } → 201 highlight.
    def create
      highlight = Highlight.create_for!(current_user, title: params[:title], story_ids: params[:story_ids],
        cover_story_id: params[:cover_story_id])
      render json: ApiJson.highlight(highlight.reload), status: :created
    end

    # PATCH /v1/highlights/:id { title?, cover_story_id?, add_story_ids?, remove_story_ids?, story_ids? (orden completo) }
    def update
      highlight = find_visible
      return forbidden unless highlight.user_id == current_user.id

      attrs = params.permit(:title, :cover_story_id, story_ids: [], add_story_ids: [], remove_story_ids: []).to_h.symbolize_keys
      # `story_ids: []` (lista vacía) no llega en permit con JSON; se respeta si vino.
      %i[story_ids add_story_ids remove_story_ids].each { attrs[_1] ||= [] if params.key?(_1) }
      attrs[:cover_story_id] = params[:cover_story_id] if params.key?(:cover_story_id)
      highlight.apply!(attrs)
      render json: ApiJson.highlight(highlight.reload)
    end

    # PATCH /v1/me/highlights/order { ids: [..] } → { ok: true }
    def reorder
      Highlight.reorder_for!(current_user, params[:ids])
      render json: { ok: true }
    end

    # DELETE /v1/highlights/:id → 204 (no borra las stories). El autor o un admin (queda en la bitácora).
    def destroy
      highlight = find_visible
      return forbidden unless highlight.deletable_by?(current_user)

      highlight.user_id == current_user.id ? highlight.destroy! : AdminAction.destroy_highlight!(current_user, highlight)
      head :no_content
    end

    private
      def find_visible
        Highlight.visible_to(current_user).find(params[:id])
      end

      def forbidden
        render json: { error: I18n.t("api.highlight_not_yours") }, status: :forbidden
      end
  end
end
