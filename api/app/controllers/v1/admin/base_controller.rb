module V1
  module Admin
    # Panel de admin: todo pide sesión y users.admin. Cada acción que cambia algo queda en admin_actions.
    class BaseController < ApplicationController
      PAGE_SIZE = 30

      before_action :require_admin

      rescue_from AdminAction::NotAllowed, with: ->(e) { render json: { error: e.message }, status: :unprocessable_entity }

      private
        def require_admin
          render json: { error: I18n.t("api.admins_only") }, status: :forbidden unless current_user&.admin?
        end

        # Recientes primero, de 30 en 30 por id (`before`).
        def admin_page(scope)
          scope = scope.where(scope.arel_table[:id].lt(params[:before].to_i)) if params[:before].present?
          scope.reorder(id: :desc).limit(PAGE_SIZE).to_a
        end

        def next_before(records)
          records.size == PAGE_SIZE ? records.last.id : nil
        end

        def log!(action, target = nil, **details)
          AdminAction.log!(current_user, action, target, **details)
        end

        def find_user
          User.find_by!(username: params[:user_username] || params[:username])
        end
    end
  end
end
