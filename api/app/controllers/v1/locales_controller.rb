module V1
  # GET /v1/locales — idiomas que ofrece el API (los clientes traen además su propia lista).
  class LocalesController < ApplicationController
    allow_unauthenticated_access
    public_rate_limit to: 120

    def index
      render json: { items: Locales.list, default: Locales.default }
    end
  end
end
