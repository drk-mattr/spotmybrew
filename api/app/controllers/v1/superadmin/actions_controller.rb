module V1
  module Superadmin
    # Acciones del superadmin (además de todo /v1/admin/*). Todo queda en admin_actions.
    class ActionsController < BaseController
      # POST /v1/superadmin/users/:id/admin
      def grant_admin
        user = User.find(params[:id])
        user.update_columns(admin: true, updated_at: Time.current)
        log!("grant_admin", user, username: user.username)
        render json: { ok: true, admin: true }
      end

      # DELETE /v1/superadmin/users/:id/admin — un superadmin sigue siendo admin mientras esté en SUPERADMIN_EMAILS.
      def revoke_admin
        user = User.find(params[:id])
        raise AdminAction::NotAllowed, I18n.t("api.cannot_change_own_admin") if user.id == current_user.id

        user.update_columns(admin: false, updated_at: Time.current)
        log!("revoke_admin", user, username: user.username)
        render json: { ok: true, admin: user.admin? }
      end

      # DELETE /v1/superadmin/sessions/:id — cierra esa sesión (el token deja de servir).
      def destroy_session
        session = Session.find(params[:id])
        session.destroy!
        log!("delete_session", session, user_id: session.user_id, device_name: session.device_name)
        head :no_content
      end

      # DELETE /v1/superadmin/comments/:id
      def destroy_comment
        AdminAction.destroy_comment!(current_user, Comment.includes(:checkin).find(params[:id]))
        head :no_content
      end

      # POST /v1/superadmin/push_test { user_id } — manda un push de prueba a todos sus dispositivos (en su idioma)
      # y regresa el resultado de cada uno.
      def push_test
        user = User.find(params.require(:user_id))
        results = user.devices.to_a.map do |device|
          locale = Locales.normalize(user.locale) || Locales.normalize(device.locale) || Locales.default
          message = I18n.with_locale(locale) do
            Push::Message.new(title: I18n.t("push.title"), body: I18n.t("push.test"), badge: nil,
              data: { kind: "test", target: { type: "user", id: user.id, username: user.username } })
          end
          delivery = Push.deliver(device, message, kind: "test")
          { device_id: device.id, platform: device.platform, status: delivery.status, error: delivery.error }
        end
        log!("push_test", user, devices: results.size)
        render json: { devices: results.size, results: results }
      end
    end
  end
end
