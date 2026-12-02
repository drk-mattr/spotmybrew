module V1
  class MeController < ApplicationController
    # GET /v1/me
    def show
      render json: ApiJson.me(current_user)
    end

    # PATCH /v1/me { username, display_name, avatar (signed_id) }
    def update
      attrs = params.permit(:username, :display_name, :avatar)
      current_user.update!(attrs.compact_blank)
      render json: ApiJson.me(current_user)
    end

    CONFIRMATION = "ELIMINAR"

    # DELETE /v1/me { confirm: "ELIMINAR" } — borra la cuenta y todos sus datos para siempre.
    def destroy
      unless params[:confirm].to_s.strip == CONFIRMATION
        return render json: { error: "Escribe #{CONFIRMATION} para confirmar" }, status: :unprocessable_entity
      end

      current_user.destroy_account!
      head :no_content
    end
  end
end
