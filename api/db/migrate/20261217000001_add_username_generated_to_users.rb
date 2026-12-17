# @usuario automático (UsernameGenerator): las cuentas nuevas nacen con uno ("cinnamonlatte", "ipawestcoast")
# y `username_generated` queda prendido hasta que la persona elija el suyo. Backfill: las cuentas que hoy
# no tienen username reciben uno automático.
class AddUsernameGeneratedToUsers < ActiveRecord::Migration[8.0]
  class MigrationUser < ApplicationRecord
    self.table_name = "users"
  end

  def up
    add_column :users, :username_generated, :boolean, null: false, default: false

    MigrationUser.where(username: nil).order(:id).find_each do |user|
      user.update_columns(username: UsernameGenerator.generate, username_generated: true)
    end
  end

  def down
    remove_column :users, :username_generated
  end
end
