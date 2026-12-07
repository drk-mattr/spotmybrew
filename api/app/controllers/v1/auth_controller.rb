module V1
  class AuthController < ApplicationController
    allow_unauthenticated_access only: %i[code verify]

    rate_limit to: 5, within: 15.minutes, only: :code,
      by: -> { "#{request.remote_ip}:#{params[:email].to_s.downcase}" },
      with: -> { render json: { error: I18n.t("api.too_many_attempts") }, status: :too_many_requests }

    rate_limit to: 10, within: 15.minutes, only: :verify,
      by: -> { request.remote_ip },
      with: -> { render json: { error: I18n.t("api.too_many_attempts") }, status: :too_many_requests }

    # POST /v1/auth/code { email }
    def code
      return head(:accepted) if ReviewLogin.email?(params.require(:email))

      _record, code = LoginCode.issue!(params.require(:email))
      LoginCodeMailer.code(params[:email].to_s.strip.downcase, code).deliver_later
      head :accepted
    end

    # POST /v1/auth/verify { email, code, ref? } → { token, user }. `ref` (username de quien te invitó) solo
    # cuenta si la cuenta se crea aquí; inválido, suspendido o bloqueado se ignora sin error.
    def verify
      email = params.require(:email)

      code = params.require(:code)
      valid = ReviewLogin.email?(email) ? ReviewLogin.valid_code?(code) : LoginCode.redeem(email, code)
      unless valid
        return render json: { error: I18n.t("api.invalid_code") }, status: :unauthorized
      end

      user = User.find_or_create_by!(email: email.to_s.strip.downcase)
      return render json: { error: I18n.t("api.account_suspended") }, status: :forbidden if user.banned?

      user.attribute_invite!(params[:ref]) if user.previously_new_record? && params[:ref].present?

      user.promote_admin_from_env!
      _session, token = Session.start!(user, device_name: request.user_agent)
      render json: { token: token, user: ApiJson.me(user) }, status: :created
    end

    # DELETE /v1/auth/session
    def destroy
      Current.session.destroy
      head :no_content
    end
  end
end
