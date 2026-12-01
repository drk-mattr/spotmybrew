# Un mismo mapa para cafeterías y cervecerías: `kind` distingue el tipo de lugar.
class AddKindToCafes < ActiveRecord::Migration[8.0]
  def change
    add_column :cafes, :kind, :string, null: false, default: "coffee"
    add_index :cafes, [ :city, :kind ]
  end
end
