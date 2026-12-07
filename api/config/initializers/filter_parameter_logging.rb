Rails.application.config.filter_parameters += [
  :passw, :email, :secret, :token, :_key, :crypt, :salt, :certificate, :otp, :ssn, :cvv, :cvc, :code
]

# Ubicación (v9: avisos de lugares cerca): nunca en los logs. Exacto, para no tapar `latest_*` ni similares.
Rails.application.config.filter_parameters += [ /\A(lat|lng)\z/ ]
