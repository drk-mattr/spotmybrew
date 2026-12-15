# @handles de personas (users.username) y lugares (cafes.handle). Comparten un solo espacio de nombres para
# que cada "@algo" apunte a una sola cosa. Usernames: a-z0-9_ (3-20, los elige la persona). Lugares: a-z0-9 y
# guiones, se arman con el nombre al crearse ("Cafe Imelda" → cafe-imelda; si ya existe, cafe-imelda-2…) y no
# cambian, igual que el slug.
module Handle
  extend self

  PLACE_MAX = 40
  # Máximo de menciones que se toman de un solo texto.
  MAX_PER_TEXT = 10
  # "@cafe-imelda" dentro de un texto. No cuenta si va pegado a letras o números (correos: ana@x.com) y no
  # termina en guion ("@ana-" = "@ana").
  PATTERN = /(?<![\p{Alnum}_@.\-])@([a-z0-9](?:[a-z0-9_\-]*[a-z0-9_])?)/i

  # Handles mencionados en `text`, sin repetir y en minúsculas.
  def extract(text)
    text.to_s.scan(PATTERN).flatten.map(&:downcase).uniq.first(MAX_PER_TEXT)
  end

  # "Café Imelda" → "cafe-imelda" (sin acentos, solo a-z0-9_ y guiones).
  def place_base(name)
    base = name.to_s.parameterize.first(PLACE_MAX).delete_suffix("-")
    base.empty? ? "lugar" : base
  end

  # ¿Ya es de alguien (persona o lugar)?
  def taken?(handle)
    handle = handle.to_s.downcase
    User.exists?(username: handle) || Cafe.exists?(handle: handle)
  end

  # Handle libre para un lugar nuevo: el base y, si ya existe, -2, -3… (el índice único atrapa la carrera).
  def free_place_handle(name)
    base = place_base(name)
    taken = Cafe.where("handle = :base OR handle LIKE :like", base: base, like: "#{Cafe.sanitize_sql_like(base)}-%").pluck(:handle).to_set
    # Los usernames no llevan guiones: solo pueden chocar con el base.
    taken << base if User.exists?(username: base) || base.in?(User::RESERVED_USERNAMES)
    handle = base
    n = 1
    handle = "#{base}-#{n += 1}" while taken.include?(handle)
    handle
  end
end
