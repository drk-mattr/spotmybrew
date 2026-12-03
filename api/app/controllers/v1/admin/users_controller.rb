module V1
  module Admin
    class UsersController < BaseController
      # GET /v1/admin/users?q=&before=<id> — q busca en username, nombre y email.
      def index
        scope = User.includes(avatar_attachment: :blob)
        phrase = Drink.normalize_name(params[:q]).delete_prefix("@").strip
        if phrase.present?
          scope = scope.where("users.username LIKE :q OR users.normalized_display_name LIKE :q OR lower(users.email::text) LIKE :e",
            q: "%#{User.sanitize_sql_like(phrase)}%", e: "%#{User.sanitize_sql_like(params[:q].to_s.strip.downcase)}%")
        end
        users = admin_page(scope)
        following = Follow.where(follower_id: users.map(&:id)).group(:follower_id).count
        followers = Follow.where(followed_id: users.map(&:id)).group(:followed_id).count
        items = users.map do |user|
          ApiJson.admin_user(user, following_count: following.fetch(user.id, 0), followers_count: followers.fetch(user.id, 0))
        end
        render json: { items: items, next_before: next_before(users) }
      end

      # DELETE /v1/admin/users/:username — borra la cuenta igual que "Eliminar mi cuenta".
      def destroy
        user = find_user
        raise AdminAction::NotAllowed, "No puedes borrar tu propia cuenta desde el panel" if user.id == current_user.id
        raise AdminAction::NotAllowed, "No puedes borrar a otro administrador" if user.admin?

        log!("delete_user", user, username: user.username, email: user.email)
        user.destroy_account!
        head :no_content
      end
    end
  end
end
