# Los argumentos del job del mailer incluyen el código de entrada en claro.
# No deben quedar en los logs.
Rails.application.config.after_initialize do
  ActionMailer::MailDeliveryJob.log_arguments = false
end
