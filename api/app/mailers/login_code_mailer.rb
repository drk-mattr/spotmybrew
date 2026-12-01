class LoginCodeMailer < ApplicationMailer
  def code(email, code)
    @code = code
    mail(to: email, subject: "#{code} es tu código de SpotMyBrew")
  end
end
