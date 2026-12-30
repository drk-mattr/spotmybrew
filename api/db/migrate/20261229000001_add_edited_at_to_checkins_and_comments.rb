# Editar calificaciones y comentarios (v12): cuándo se editó por última vez (null = nunca).
class AddEditedAtToCheckinsAndComments < ActiveRecord::Migration[8.0]
  def change
    add_column :checkins, :edited_at, :datetime
    add_column :comments, :edited_at, :datetime
  end
end
