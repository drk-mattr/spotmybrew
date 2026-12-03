# Auth por bearer token: `Authorization: Bearer <token>`.
module Authentication
  extend ActiveSupport::Concern

  included do
    before_action :require_authentication
  end

  class_methods do
    def allow_unauthenticated_access(**options)
      skip_before_action :require_authentication, **options
    end

    # Lectura pública: no pide token, pero si llega uno válido se usa (p. ej. para `following`).
    def allow_public_access(**options)
      allow_unauthenticated_access(**options)
      before_action :resume_session, **options
    end

    # Límite generoso por IP para endpoints públicos (evita scraping masivo sin estorbar a la web).
    def public_rate_limit(to:, within: 1.minute, **options)
      rate_limit to: to, within: within, by: -> { request.remote_ip },
        with: -> { render json: { error: "Demasiadas solicitudes. Intenta en un momento." }, status: :too_many_requests },
        **options
    end
  end

  private
    def require_authentication
      resume_session || render(json: { error: "No autorizado" }, status: :unauthorized)
    end

    def resume_session
      Current.session ||= authenticate_with_http_token do |token, _options|
        # Los usuarios suspendidos ya no tienen sesiones; por si acaso, tampoco se aceptan.
        Session.find_by_token(token)&.then { _1.user.banned? ? nil : _1.tap(&:touch_usage!) }
      end
    end

    def current_user
      Current.user
    end
end
