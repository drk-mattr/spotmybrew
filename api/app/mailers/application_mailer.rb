class ApplicationMailer < ActionMailer::Base
  default from: ENV.fetch("MAIL_FROM", "SpotMyBrew <hola@spotmybrew.com>")
end
