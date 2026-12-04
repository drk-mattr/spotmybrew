# Idiomas del API. La lista sale de config.i18n.available_locales (Spotmybrew::SUPPORTED_LOCALES):
# agregar un idioma = config/locales/<código>.yml + su código en esa lista.
module Locales
  extend self

  def codes
    I18n.available_locales.map(&:to_s)
  end

  def default
    I18n.default_locale.to_s
  end

  def supported?(code)
    code.to_s.in?(codes)
  end

  # Normaliza "en-US" / "EN" → "en"; nil si no lo soportamos.
  def normalize(code)
    base = code.to_s.strip.downcase.split(/[-_]/).first
    base if supported?(base)
  end

  # El primer idioma soportado de un header Accept-Language ("en-US,en;q=0.9,es;q=0.8"), por calidad.
  def from_accept_language(header)
    header.to_s.split(",").each_with_index.filter_map { |part, index|
      tag, *params = part.split(";").map(&:strip)
      q = params.find { _1.start_with?("q=") }&.delete_prefix("q=")
      quality = q ? Float(q, exception: false) || 0 : 1.0
      [ normalize(tag), -quality, index ] if quality.positive?
    }.sort_by { [ _2, _3 ] }.find(&:first)&.first
  end

  # Idioma de un usuario (su configuración) o el default.
  def for_user(user)
    normalize(user&.locale) || default
  end

  def list
    codes.map { { code: _1, name: I18n.t("locale_name", locale: _1) } }
  end
end
