module V1
  # Sugerencias de gente a seguir (v8, con sesión).
  class SuggestionsController < ApplicationController
    DEFAULT_LIMIT = 20
    MAX_LIMIT = 50

    rate_limit to: 60, within: 1.minute, by: -> { Current.user&.id || request.remote_ip },
      with: -> { render json: { error: I18n.t("api.too_many_requests") }, status: :too_many_requests }

    # GET /v1/suggestions?limit=20&lat=&lng= → { items: [{ user, reason, mutuals_count, mutuals }] }
    def index
      limit = params.fetch(:limit, DEFAULT_LIMIT).to_i.clamp(1, MAX_LIMIT)
      lat, lng = coords
      render json: { items: Suggestions.new(current_user, limit: limit, lat: lat, lng: lng).items }
    end

    # POST /v1/suggestions/:username/dismiss → { ok: true }. No vuelve a salir en 90 días.
    def dismiss
      other = User.find_by!(username: params[:username].to_s.downcase.delete_prefix("@"))
      SuggestionDismissal.dismiss!(current_user, other) unless other.id == current_user.id
      render json: { ok: true }
    end
  end
end
