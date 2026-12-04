# Configuración del usuario (v6): idioma, comentarios en sus posts y qué avisos push quiere.
# `push_settings` solo guarda lo que el usuario cambió; una llave ausente = prendido.
class AddSettingsToUsers < ActiveRecord::Migration[8.0]
  def change
    add_column :users, :locale, :string, limit: 10
    add_column :users, :comments_enabled, :boolean, default: false, null: false
    add_column :users, :push_settings, :jsonb, default: {}, null: false
  end
end
