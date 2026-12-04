module V1
  module Superadmin
    # Panel del superadmin (correos en SUPERADMIN_EMAILS). Sin sesión o sin ser superadmin → 404, para no
    # revelar que existe. Nunca expone token_digest, códigos de login ni secretos.
    class BaseController < ApplicationController
      PAGE_SIZE = 50

      allow_public_access
      before_action :require_superadmin

      rescue_from AdminAction::NotAllowed, with: ->(e) { render json: { error: e.message }, status: :unprocessable_entity }

      private
        def require_superadmin
          render json: { error: I18n.t("api.not_found") }, status: :not_found unless current_user&.superadmin?
        end

        def log!(action, target = nil, **details)
          AdminAction.log!(current_user, action, target, **details)
        end

        # Usuario corto para las tablas (con email: solo lo ve el superadmin).
        def mini_user(user)
          user && { id: user.id, username: user.username, display_name: user.display_name, email: user.email }
        end
    end
  end
end
