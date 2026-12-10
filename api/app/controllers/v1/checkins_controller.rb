module V1
  class CheckinsController < ApplicationController
    allow_public_access only: :show
    public_rate_limit to: 300, only: :show
    rate_limit to: 10, within: 1.minute, only: :create,
      by: -> { Current.user&.id || request.remote_ip },
      with: -> { render json: { error: I18n.t("api.too_fast") }, status: :too_many_requests }

    # POST /v1/checkins { place_id | cafe_id, rating, drink, note, photo (signed_id) }
    def create
      cafe = find_cafe
      checkin = current_user.checkins.new(checkin_params.merge(cafe: cafe))

      if checkin.save
        render json: { checkin: ApiJson.checkin(checkin.reload, liked_ids: Set.new, reposted_ids: Set.new), cafes_count: current_user.reload.cafes_count }, status: :created
      else
        render_errors(checkin)
      end
    rescue PlacesClient::Error
      render json: { error: I18n.t("api.place_not_found") }, status: :bad_gateway
    end

    # GET /v1/checkins/:id — el check-in como en los feeds (para abrirlo desde un push o un aviso). 404 si no
    # existe, si su autor está baneado, si hay un bloqueo en cualquier dirección con quien lo pide o si es de una
    # cuenta privada que no sigue (v10).
    def show
      checkin = Checkin.visible_both_ways(current_user).with_includes.find_by_param!(params[:id])
      render json: ApiJson.checkin(checkin, **Checkin.viewer_flags(current_user, [ checkin ]))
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
          Cafe.find_by_param!(params[:cafe_id])
        else
          Cafe.from_place!(params.require(:place_id), creator: current_user)
        end
      end

      def checkin_params
        params.permit(:rating, :drink, :note, :photo).compact_blank
      end
  end
end
