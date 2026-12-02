# Cualquier ciudad: `city` es la llave normalizada (ranking por ciudad y tipo), `city_name` la que se
# muestra ("Phoenix") y `country_code` el país ISO de 2 letras. Los lugares existentes son de Tijuana.
class AddCityNameAndCountryToCafes < ActiveRecord::Migration[8.0]
  def up
    add_column :cafes, :city_name, :string
    add_column :cafes, :country_code, :string, limit: 2

    execute "UPDATE cafes SET city_name = 'Tijuana', country_code = 'MX' WHERE city = 'tijuana'"
    execute "UPDATE cafes SET city_name = initcap(city) WHERE city_name IS NULL AND city <> 'otra'"
  end

  def down
    remove_column :cafes, :country_code
    remove_column :cafes, :city_name
  end
end
