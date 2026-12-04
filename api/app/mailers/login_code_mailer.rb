class LoginCodeMailer < ApplicationMailer
  def code(email, code)
    @code = code
    # El código va en el fragmento (#): el navegador no lo manda a ningún servidor.
    host = ENV.fetch("APP_HOST", "spotmybrew.com")
    @login_url = "https://#{host}/entrar#e=#{ERB::Util.url_encode(email)}&c=#{code}"
    mail(to: email, subject: t("login_code_mailer.code.subject", code: code))
  end
end
