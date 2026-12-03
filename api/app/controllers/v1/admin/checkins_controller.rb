module V1
  module Admin
    class CheckinsController < BaseController
      # DELETE /v1/admin/checkins/:id — borra foto, likes y avisos; recalcula stats.
      def destroy
        AdminAction.destroy_checkin!(current_user, Checkin.find(params[:id]))
        head :no_content
      end
    end
  end
end
