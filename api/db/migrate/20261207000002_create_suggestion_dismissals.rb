# Sugerencias de gente a seguir (v8): a quién descartaste (no vuelve a salir en 90 días).
class CreateSuggestionDismissals < ActiveRecord::Migration[8.0]
  def change
    create_table :suggestion_dismissals do |t|
      t.references :user, null: false, index: false, foreign_key: { on_delete: :cascade }
      t.references :dismissed_user, null: false, foreign_key: { to_table: :users, on_delete: :cascade }
      t.datetime :created_at, null: false
    end
    add_index :suggestion_dismissals, %i[user_id dismissed_user_id], unique: true
  end
end
