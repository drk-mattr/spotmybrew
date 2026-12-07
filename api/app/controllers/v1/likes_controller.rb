module V1
  class LikesController < ApplicationController
    PAGE_SIZE = 30

    allow_public_access only: :index
    public_rate_limit to: 300, only: :index
    rate_limit to: 60, within: 1.minute, only: %i[create destroy], by: -> { Current.user&.id || request.remote_ip },
      with: -> { render json: { error: I18n.t("api.too_fast") }, status: :too_many_requests }

    # POST /v1/checkins/:checkin_id/like — idempotente. 422 si hay un bloqueo entre tú y el autor; 404 si es de
    # una cuenta privada que no sigues.
    def create
      checkin = Checkin.shared_with(current_user).find(params[:checkin_id])
      unless current_user.likes.exists?(checkin: checkin)
        begin
          current_user.likes.create!(checkin: checkin)
        rescue ActiveRecord::RecordNotUnique
          # Otro request ganó la carrera: ya está.
        end
      end
      render json: { liked: true, likes_count: checkin.reload.likes_count }
    end

    # DELETE /v1/checkins/:checkin_id/like — idempotente.
    def destroy
      checkin = Checkin.find(params[:checkin_id])
      current_user.likes.where(checkin: checkin).destroy_all
      render json: { liked: false, likes_count: checkin.reload.likes_count }
    end

    # GET /v1/checkins/:id/likes?before=<like_id> — quién dio like, más recientes primero, de 30 en 30.
    def index
      checkin = Checkin.shared_with(current_user).find(params[:id])
      scope = checkin.likes.where(user_id: User.without_blocks_with(current_user).select(:id))
      scope = scope.where(id: ...params[:before].to_i) if params[:before].present?
      likes = scope.includes(user: { avatar_attachment: :blob }).order(id: :desc).limit(PAGE_SIZE).to_a

      render json: {
        items: ApiJson.users(likes.map(&:user), viewer: current_user),
        next_before: likes.size == PAGE_SIZE ? likes.last.id : nil
      }
    end
  end
end
