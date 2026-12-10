module V1
  # Acortador: https://spotmybrew.com/s/<code>.
  class LinksController < ApplicationController
    # Header con el que la web (su servidor) manda los datos del visitante cuando sirve /s/<code>.
    SECRET_HEADER = "X-Short-Link-Secret"

    allow_public_access only: :create
    allow_unauthenticated_access only: :open

    rate_limit to: 30, within: 1.minute, only: :create, by: -> { Current.user&.id || request.remote_ip },
      with: -> { render json: { error: I18n.t("api.too_many_requests") }, status: :too_many_requests }
    # La web llama por todos sus visitantes: el límite va por la IP del visitante.
    rate_limit to: 120, within: 1.minute, only: :open, by: -> { visitor_ip },
      with: -> { render json: { error: I18n.t("api.too_many_requests") }, status: :too_many_requests }

    rescue_from ShortLink::InvalidTarget, with: -> { render json: { error: I18n.t("api.invalid_link") }, status: :unprocessable_entity }

    # POST /v1/links { path, channel? } → { code, url, path }. `path` es la URL pública ("/cafeterias/<slug>",
    # "/cafeterias/<slug>?checkin=<public_id>", "/u/<username>", "/i/<username>") o la URL completa de
    # spotmybrew.com. Con sesión el link es tuyo; se reutiliza el mismo para el mismo destino y canal.
    def create
      link = ShortLink.for!(user: current_user, path: params.require(:path), channel: params[:channel])
      render json: json(link), status: link.previously_new_record? ? :created : :ok
    end

    # POST /v1/links/:code/open { via: "app"|"web", platform?, referrer? } → { code, path, url }.
    # Cuenta el clic. Las apps lo llaman al abrir un link /s/ (universal link / app link); la web, al servirlo.
    def open
      link = ShortLink.find_by!(code: params[:code].to_s)
      ShortLinkClick.new(link, via: params[:via], platform: params[:platform], ip: visitor_ip,
        user_agent: trusted_web? ? params[:visitor_ua] : request.user_agent,
        country: trusted_web? ? params[:visitor_country] : request.headers["X-Visitor-Country"],
        referrer: trusted_web? ? params[:referrer] : nil).record!
      render json: json(link)
    end

    private
      def json(link)
        { code: link.code, url: link.url, path: link.path }
      end

      def trusted_web?
        return @trusted_web if defined?(@trusted_web)
        secret = ENV["SHORT_LINK_SECRET"].to_s
        given = request.headers[SECRET_HEADER].to_s
        @trusted_web = secret.present? && ActiveSupport::SecurityUtils.secure_compare(secret, given)
      end

      def visitor_ip
        (trusted_web? && params[:visitor_ip].presence) || request.remote_ip
      end
  end
end
