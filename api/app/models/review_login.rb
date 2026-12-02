# Cuenta demo para App Review / Google Play: los revisores no reciben nuestro correo.
# Si REVIEW_LOGIN_EMAIL y REVIEW_LOGIN_CODE (6 dígitos) están configurados, ese email no recibe correo
# y entra con ese código fijo. Sin las dos variables no cambia nada.
module ReviewLogin
  extend self

  def enabled?
    ENV["REVIEW_LOGIN_EMAIL"].present? && ENV["REVIEW_LOGIN_CODE"].to_s.match?(/\A\d{6}\z/)
  end

  def email?(email)
    enabled? && email.to_s.strip.casecmp?(ENV["REVIEW_LOGIN_EMAIL"].strip)
  end

  def valid_code?(code)
    enabled? && ActiveSupport::SecurityUtils.secure_compare(code.to_s.strip, ENV["REVIEW_LOGIN_CODE"])
  end
end
