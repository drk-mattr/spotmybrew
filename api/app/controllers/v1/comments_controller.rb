module V1
  class CommentsController < ApplicationController
    PAGE_SIZE = 30

    allow_public_access only: :index
    public_rate_limit to: 300, only: :index
    rate_limit to: 30, within: 10.minutes, only: %i[create update], by: -> { Current.user&.id || request.remote_ip },
      with: -> { render json: { error: I18n.t("api.too_many_comments") }, status: :too_many_requests }

    # GET /v1/checkins/:checkin_id/comments?before=<id> — de 30 en 30; dentro de la página, más viejos
    # primero (orden de conversación). `next_before` trae la página anterior (más vieja).
    def index
      checkin = find_checkin
      scope = checkin.comments.visible_to(current_user)
      scope = scope.where(id: ...params[:before].to_i) if params[:before].present?
      comments = scope.includes(user: { avatar_attachment: :blob }).preload(mentions: :mentionable).order(id: :desc).limit(PAGE_SIZE).to_a
      comments.each { _1.checkin = checkin }

      render json: {
        items: comments.reverse.map { ApiJson.comment(_1, viewer: current_user) },
        next_before: comments.size == PAGE_SIZE ? comments.last.id : nil
      }
    end

    # POST /v1/checkins/:checkin_id/comments { body } → 201 comment. 422 si el autor no tiene los comentarios
    # habilitados o si hay un bloqueo entre los dos.
    def create
      checkin = find_checkin
      comment = checkin.comments.create!(user: current_user, body: params[:body].to_s)
      render json: ApiJson.comment(comment, viewer: current_user), status: :created
    end

    # PATCH /v1/comments/:id { body } — solo su autor. Las menciones nuevas avisan; las que ya estaban, no.
    def update
      comment = Comment.where(checkin_id: Checkin.visible_both_ways(current_user).select(:id)).find(params[:id])
      return render json: { error: I18n.t("api.cannot_edit_comment") }, status: :forbidden unless comment.editable_by?(current_user)

      comment.update!(body: params[:body].to_s)
      render json: ApiJson.comment(comment.reload, viewer: current_user)
    end

    # DELETE /v1/comments/:id — el autor del comentario, el autor del check-in o un admin.
    def destroy
      comment = Comment.includes(:checkin).find(params[:id])
      unless comment.deletable_by?(current_user)
        return render json: { error: I18n.t("api.cannot_delete_comment") }, status: :forbidden
      end

      if comment.user_id == current_user.id || comment.checkin.user_id == current_user.id
        comment.destroy!
      else
        AdminAction.destroy_comment!(current_user, comment)
      end
      head :no_content
    end

    private
      # Los check-ins de usuarios suspendidos no existen salvo para los admins; los de cuentas privadas que no
      # sigues tampoco (v10).
      def find_checkin
        scope = current_user&.admin? ? Checkin.all : Checkin.by_active_users.shared_with(current_user)
        scope.includes(:user).find(params[:checkin_id])
      end
  end
end
