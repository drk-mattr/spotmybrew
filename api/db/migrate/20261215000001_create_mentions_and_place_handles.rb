# Menciones con @: los lugares reciben un @handle a partir de su nombre ("Cafe Imelda" → cafe-imelda; si ya
# existe, cafe-imelda-2…) y cada @ escrito en un comentario, nota de calificación o mensaje queda guardado
# como mención (así el link sigue sirviendo aunque la persona cambie de username).
class CreateMentionsAndPlaceHandles < ActiveRecord::Migration[8.0]
  class MigrationCafe < ApplicationRecord
    self.table_name = "cafes"
  end

  def up
    add_column :cafes, :handle, :string, limit: 50

    # Backfill por antigüedad: el lugar más viejo se queda con el handle sin número. Un solo espacio de
    # nombres con los usernames (que no llevan guiones, así que solo pueden chocar con el handle base).
    taken = select_values("SELECT username FROM users WHERE username IS NOT NULL").map(&:downcase).to_set
    taken.merge(User::RESERVED_USERNAMES)
    MigrationCafe.order(:created_at, :id).find_each do |cafe|
      base = Handle.place_base(cafe.name)
      handle = base
      n = 1
      handle = "#{base}-#{n += 1}" while taken.include?(handle)
      taken << handle
      cafe.update_columns(handle: handle)
    end

    change_column_null :cafes, :handle, false
    add_index :cafes, :handle, unique: true

    create_table :mentions do |t|
      t.references :subject, polymorphic: true, null: false, index: false
      t.references :mentionable, polymorphic: true, null: false
      # Tal cual se escribió (sin la @), para ubicarlo en el texto.
      t.string :handle, null: false, limit: 50
      t.datetime :created_at, null: false
    end
    add_index :mentions, %i[subject_type subject_id mentionable_type mentionable_id], unique: true, name: "index_mentions_uniqueness"
  end

  def down
    drop_table :mentions
    remove_column :cafes, :handle
  end
end
