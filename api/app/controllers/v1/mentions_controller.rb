module V1
  # Autocompletado de @menciones (comentarios, nota de la calificación, mensajes).
  class MentionsController < ApplicationController
    LIMIT = 5

    rate_limit to: 120, within: 1.minute, only: :suggestions, by: -> { Current.user&.id || request.remote_ip },
      with: -> { render json: { error: I18n.t("api.too_many_requests") }, status: :too_many_requests }

    # GET /v1/mentions/suggestions?q=caf → { items: [{ type: "user", handle, username, display_name, avatar_url }
    # | { type: "cafe", handle, slug, name, kind, city_name }] }. Personas primero (las que sigues antes), luego
    # lugares; dentro de cada grupo, los que empiezan con `q` antes.
    def suggestions
      phrase = Drink.normalize_name(params[:q]).delete_prefix("@").strip
      return render(json: { items: [] }) if phrase.empty?

      render json: { items: (users(phrase) + places(phrase)).map { ApiJson.mention_suggestion(_1) } }
    end

    private
      def users(phrase)
        prefix = User.sanitize_sql_array([ "CASE WHEN users.username LIKE ? THEN 0 ELSE 1 END", "#{User.sanitize_sql_like(phrase)}%" ])
        followed = User.sanitize_sql_array([ "CASE WHEN EXISTS (SELECT 1 FROM follows WHERE follows.follower_id = ? AND follows.followed_id = users.id) THEN 0 ELSE 1 END", current_user.id ])
        User.matching(phrase).where.not(username: nil).where.not(id: current_user.id).without_blocks_with(current_user)
          .includes(avatar_attachment: :blob)
          .order(Arel.sql("#{followed} ASC, #{prefix} ASC, users.username ASC"))
          .limit(LIMIT).to_a
      end

      def places(phrase)
        like = "#{Cafe.sanitize_sql_like(phrase.parameterize)}%"
        prefix = Cafe.sanitize_sql_array([ "CASE WHEN cafes.handle LIKE ? THEN 0 ELSE 1 END", like ])
        Cafe.where("cafes.handle LIKE ?", like).or(Cafe.name_matching(phrase))
          .order(Arel.sql("#{prefix} ASC, cafes.checkins_count DESC, cafes.handle ASC"))
          .limit(LIMIT).to_a
      end
  end
end
