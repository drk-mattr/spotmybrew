# Para buscar personas sin importar acentos ni mayúsculas: "José" se encuentra con "jose".
# Autocontenida (no usa los modelos de la app).
class AddNormalizedDisplayNameToUsers < ActiveRecord::Migration[8.0]
  class MigrationUser < ActiveRecord::Base
    self.table_name = "users"
  end

  def up
    add_column :users, :normalized_display_name, :string

    MigrationUser.where.not(display_name: [ nil, "" ]).find_each do |user|
      normalized = I18n.transliterate(user.display_name.squish).downcase.squish
      user.update_columns(normalized_display_name: normalized)
    end
  end

  def down
    remove_column :users, :normalized_display_name
  end
end
