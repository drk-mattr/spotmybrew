module V1
  # Configuración del usuario: idioma, comentarios en sus posts y avisos push por kind.
  class SettingsController < ApplicationController
    # GET /v1/me/settings
    def show
      render json: ApiJson.settings(current_user)
    end

    # PATCH /v1/me/settings { locale?, comments_enabled?, push?: { follow: bool, … } } — parcial.
    def update
      attrs = {}
      if params.key?(:locale)
        locale = Locales.normalize(params[:locale])
        return error(I18n.t("api.invalid_locale")) unless locale

        attrs[:locale] = locale
      end
      if params.key?(:comments_enabled)
        value = boolean(params[:comments_enabled])
        return error(I18n.t("api.invalid_setting", key: "comments_enabled")) if value.nil?

        attrs[:comments_enabled] = value
      end
      if params[:push].respond_to?(:each_pair)
        push = current_user.push_settings.dup
        params[:push].each_pair do |kind, raw|
          next unless kind.in?(User::PUSH_KINDS)

          value = boolean(raw)
          return error(I18n.t("api.invalid_setting", key: "push.#{kind}")) if value.nil?

          push[kind] = value
        end
        attrs[:push_settings] = push
      end

      current_user.update!(attrs)
      # La respuesta ya sale en el idioma nuevo.
      I18n.with_locale(Locales.for_user(current_user)) { render json: ApiJson.settings(current_user) }
    end

    private
      def boolean(value)
        return value if value == true || value == false

        { "true" => true, "1" => true, "false" => false, "0" => false }[value.to_s]
      end

      def error(message)
        render json: { error: message }, status: :unprocessable_entity
      end
  end
end
