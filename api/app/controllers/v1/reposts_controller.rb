module V1
  class RepostsController < ApplicationController
    rate_limit to: 60, within: 1.minute, by: -> { Current.user&.id || request.remote_ip },
      with: -> { render json: { error: I18n.t("api.too_fast") }, status: :too_many_requests }

    # POST /v1/checkins/:checkin_id/repost — idempotente. 422 si es tuyo o hay un bloqueo con el autor.
    def create
      checkin = Checkin.by_active_users.find(params[:checkin_id])
      unless current_user.reposts.exists?(checkin: checkin)
        begin
          current_user.reposts.create!(checkin: checkin)
        rescue ActiveRecord::RecordNotUnique
          # Otro request ganó la carrera: ya está.
        end
      end
      render json: { reposted: true, reposts_count: checkin.reload.reposts_count }
    end

    # DELETE /v1/checkins/:checkin_id/repost — idempotente.
    def destroy
      checkin = Checkin.find(params[:checkin_id])
      current_user.reposts.where(checkin: checkin).destroy_all
      render json: { reposted: false, reposts_count: checkin.reload.reposts_count }
    end
  end
end
