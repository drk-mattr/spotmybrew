module ApplicationCable
  # wss://api.spotmybrew.com/cable — auth con el mismo token de sesión que el API: `?token=<token>` o el header
  # `Authorization: Bearer <token>`. Sin token válido (o cuenta suspendida) se rechaza la conexión.
  class Connection < ActionCable::Connection::Base
    identified_by :current_user

    def connect
      self.current_user = find_user || reject_unauthorized_connection
    end

    private
      def find_user
        session = Session.find_by_token(token)
        return if session.nil? || session.user.banned?

        session.touch_usage!
        session.user
      end

      def token
        request.params[:token].presence ||
          request.authorization.to_s[/\ABearer\s+(.+)\z/i, 1]&.strip
      end
  end
end
