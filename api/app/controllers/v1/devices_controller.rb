module V1
  # Tokens de push de los teléfonos del usuario.
  class DevicesController < ApplicationController
    rate_limit to: 30, within: 1.minute, by: -> { Current.user&.id || request.remote_ip },
      with: -> { render json: { error: I18n.t("api.too_fast") }, status: :too_many_requests }

    # POST /v1/devices { token, platform: ios|android, environment: sandbox|production (iOS), app_version, locale }
    # Upsert por token: si era de otro usuario, se reasigna. → 201
    def create
      token = params.require(:token).to_s.strip
      platform = params[:platform].to_s
      return error(I18n.t("api.invalid_platform")) unless platform.in?(Device::PLATFORMS)

      environment = params[:environment].presence&.to_s
      if platform == "ios"
        environment ||= "production"
        return error(I18n.t("api.invalid_environment")) unless environment.in?(Device::ENVIRONMENTS)
      else
        environment = nil
      end

      device = Device.find_or_initialize_by(token: token)
      device.update!(user: current_user, platform: platform, environment: environment,
        app_version: params[:app_version].to_s.first(30).presence, locale: Locales.normalize(params[:locale]))
      render json: device_json(device), status: :created
    rescue ActiveRecord::RecordNotUnique
      retry
    end

    # DELETE /v1/devices/:token — al cerrar sesión. Idempotente.
    def destroy
      current_user.devices.where(token: params[:token].to_s).delete_all
      head :no_content
    end

    private
      def device_json(device)
        { id: device.id, platform: device.platform, environment: device.environment,
          app_version: device.app_version, locale: device.locale, created_at: device.created_at.iso8601 }
      end

      def error(message)
        render json: { error: message }, status: :unprocessable_entity
      end
  end
end
