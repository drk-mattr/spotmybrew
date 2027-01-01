module V1
  class MeController < ApplicationController
    # GET /v1/me
    def show
      render json: ApiJson.me(current_user.promote_admin_from_env!)
    end

    # PATCH /v1/me { username, display_name, avatar (signed_id), private (v10) }
    # `username` apaga `username_generated` (deja de pedirse "Elige tu @usuario").
    # `avatar: null` (o `remove_avatar: true`) quita la foto de perfil. `private: false` aprueba las solicitudes
    # pendientes.
    def update
      attrs = params.permit(:username, :display_name, :avatar).compact_blank
      # Mandar username (aunque sea el automático que se le sugirió) = ya lo eligió.
      attrs[:username_generated] = false if attrs[:username]
      if params.key?(:private)
        value = { true => true, false => false, "true" => true, "false" => false, "1" => true, "0" => false }[params[:private]]
        return render json: { error: I18n.t("api.invalid_setting", key: "private") }, status: :unprocessable_entity if value.nil?

        attrs[:private] = value
      end
      remove_avatar = ActiveModel::Type::Boolean.new.cast(params[:remove_avatar]) || (params.key?(:avatar) && params[:avatar].blank?)
      User.transaction do
        current_user.update!(attrs)
        current_user.avatar.purge_later if remove_avatar && attrs[:avatar].blank? && current_user.avatar.attached?
      end
      render json: ApiJson.me(current_user)
    end

    CONFIRMATION = "ELIMINAR"

    # DELETE /v1/me { confirm: "ELIMINAR" } — borra la cuenta y todos sus datos para siempre.
    def destroy
      unless params[:confirm].to_s.strip == CONFIRMATION
        return render json: { error: I18n.t("api.confirm_delete", word: CONFIRMATION) }, status: :unprocessable_entity
      end

      current_user.destroy_account!
      head :no_content
    end
  end
end
