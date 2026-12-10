class ApplicationController < ActionController::API
  include ActionController::HttpAuthentication::Token::ControllerMethods
  include Authentication

  PAGE_SIZE = 20

  rescue_from ActiveRecord::RecordNotFound, with: -> { render json: { error: I18n.t("api.not_found") }, status: :not_found }
  rescue_from ActiveRecord::RecordInvalid, with: ->(e) { render_errors(e.record) }
  rescue_from ActionController::ParameterMissing, with: ->(e) { render json: { error: e.message }, status: :bad_request }

  private
    # Todo el request (también los errores de rescue_from y los rate limits) corre en el idioma del usuario:
    # su configuración, si no el Accept-Language, si no el default (es).
    def process_action(*)
      I18n.with_locale(request_locale) { super }
    end

    def request_locale
      Locales.normalize(resume_session&.user&.locale) ||
        Locales.from_accept_language(request.headers["Accept-Language"]) || Locales.default
    end

    def paginate(scope)
      scope = scope.where(scope.arel_table[:id].lt(params[:before].to_i)) if params[:before].present?
      scope.reorder(id: :desc).limit(PAGE_SIZE).to_a
    end

    # Una página de check-ins. Con sesión, `liked` y `reposted` salen de una consulta cada uno para toda la página.
    # `extra` se agrega a la respuesta (ej. area_name).
    def render_checkins_page(scope, **extra)
      records = paginate(scope)
      flags = Checkin.viewer_flags(current_user, records)
      render json: ApiJson.page(records) { ApiJson.checkin(_1, **flags) }.merge(extra)
    end

    # Cuenta privada que quien pide no puede ver (v10): 403 con `code` para que el cliente muestre el candado.
    def render_private_account
      render json: { error: I18n.t("api.private_account"), code: "private_account" }, status: :forbidden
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

    # Personas pedidas por `usernames` (lo que mandan los clientes nuevos: los ids de usuario no se exponen en
    # URLs ni links) o por `user_ids` (apps anteriores), sin ti. → [users, cuántas se pidieron]; si alguna no
    # existe, users.size < pedidas.
    def users_from_params
      names = Array(params[:usernames]).map { _1.to_s.strip.delete_prefix("@").downcase }.compact_blank.uniq - [ current_user.username ]
      ids = Array(params[:user_ids]).map(&:to_i).uniq - [ current_user.id ]
      users = (names.any? ? User.where(username: names).to_a : []) + (ids.any? ? User.where(id: ids).to_a : [])
      [ users.uniq.reject { _1.id == current_user.id }, names.size + ids.size ]
    end

    def coords
      lat = Float(params[:lat], exception: false)
      lng = Float(params[:lng], exception: false)
      lat && lng && lat.between?(-90, 90) && lng.between?(-180, 180) ? [ lat, lng ] : [ nil, nil ]
    end
end
