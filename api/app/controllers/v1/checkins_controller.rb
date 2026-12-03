module V1
  class CheckinsController < ApplicationController
    rate_limit to: 10, within: 1.minute, only: :create,
      by: -> { Current.user&.id || request.remote_ip },
      with: -> { render json: { error: "Vas muy rápido. Espera un minuto." }, status: :too_many_requests }

    # POST /v1/checkins { place_id | cafe_id, rating, drink, note, photo (signed_id) }
    def create
      cafe = find_cafe
      checkin = current_user.checkins.new(checkin_params.merge(cafe: cafe))

      if checkin.save
        render json: { checkin: ApiJson.checkin(checkin.reload, liked_ids: Set.new), cafes_count: current_user.reload.cafes_count }, status: :created
      else
        render_errors(checkin)
      end
    rescue PlacesClient::Error
      render json: { error: "No pudimos encontrar ese lugar. Intenta de nuevo." }, status: :bad_gateway
    end

    # DELETE /v1/checkins/:id — el autor o un admin (queda en la bitácora).
    def destroy
      checkin = current_user.admin? ? Checkin.find(params[:id]) : current_user.checkins.find(params[:id])
      if checkin.user_id == current_user.id
        checkin.destroy!
      else
        AdminAction.destroy_checkin!(current_user, checkin)
      end
      head :no_content
    end

    private
      def find_cafe
        if params[:cafe_id].present?
          Cafe.find(params[:cafe_id])
        else
          Cafe.from_place!(params.require(:place_id), creator: current_user)
        end
      end

      def checkin_params
        params.permit(:rating, :drink, :note, :photo).compact_blank
      end
  end
end
