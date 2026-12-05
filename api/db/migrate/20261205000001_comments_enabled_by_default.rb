# Decisión del dueño (2026-12-05): los comentarios vienen prendidos. Cada quien los apaga en
# Configuración → Privacidad → Comentarios. Se prenden también para las cuentas que ya existen
# (la opción salió el 2026-12-04 y venía apagada sin que nadie la eligiera).
class CommentsEnabledByDefault < ActiveRecord::Migration[8.0]
  def up
    change_column_default :users, :comments_enabled, from: false, to: true
    execute "UPDATE users SET comments_enabled = TRUE WHERE comments_enabled = FALSE"
  end

  def down
    change_column_default :users, :comments_enabled, from: true, to: false
  end
end
