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
  end

  private
    def require_authentication
      resume_session || render(json: { error: "No autorizado" }, status: :unauthorized)
    end

    def resume_session
      Current.session ||= authenticate_with_http_token do |token, _options|
        Session.find_by_token(token)&.tap(&:touch_usage!)
      end
    end

    def current_user
      Current.user
    end
end
