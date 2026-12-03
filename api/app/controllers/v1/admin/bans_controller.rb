module V1
  module Admin
    class BansController < BaseController
      # POST /v1/admin/users/:username/ban
      def create
        AdminAction.ban!(current_user, find_user)
        render json: { ok: true }
      end

      # DELETE /v1/admin/users/:username/ban
      def destroy
        user = find_user
        User.transaction do
          user.unban! if user.banned?
          log!("unban_user", user, username: user.username)
        end
        render json: { ok: true }
      end
    end
  end
end
