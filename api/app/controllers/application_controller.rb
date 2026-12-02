class ApplicationController < ActionController::API
  include ActionController::HttpAuthentication::Token::ControllerMethods
  include Authentication

  PAGE_SIZE = 20

  rescue_from ActiveRecord::RecordNotFound, with: -> { render json: { error: "No encontrado" }, status: :not_found }
  rescue_from ActiveRecord::RecordInvalid, with: ->(e) { render_errors(e.record) }
  rescue_from ActionController::ParameterMissing, with: ->(e) { render json: { error: e.message }, status: :bad_request }

  private
    def paginate(scope)
      scope = scope.where(scope.arel_table[:id].lt(params[:before].to_i)) if params[:before].present?
      scope.reorder(id: :desc).limit(PAGE_SIZE).to_a
    end

    # Una página de check-ins. Con sesión, `liked` sale de una sola consulta para toda la página.
    # `extra` se agrega a la respuesta (ej. area_name).
    def render_checkins_page(scope, **extra)
      records = paginate(scope)
      liked = Checkin.liked_ids(current_user, records) if current_user
      render json: ApiJson.page(records) { ApiJson.checkin(_1, liked_ids: liked) }.merge(extra)
    end

    def render_errors(record)
      render json: { error: record.errors.full_messages.to_sentence, errors: record.errors.to_hash }, status: :unprocessable_entity
    end

    # `kind=coffee|beer`; cualquier otro valor se ignora (nil = todos los tipos).
    def kind_param
      params[:kind].to_s.presence_in(Cafe::KINDS)
    end

    # `radius_km` numérico ajustado a `range`; default si falta o no es número.
    def radius_km_param(default, range)
      km = Float(params[:radius_km].to_s, exception: false)
      km&.finite? ? km.clamp(range) : default
    end

    def coords
      lat = Float(params[:lat], exception: false)
      lng = Float(params[:lng], exception: false)
      lat && lng && lat.between?(-90, 90) && lng.between?(-180, 180) ? [ lat, lng ] : [ nil, nil ]
    end
end
