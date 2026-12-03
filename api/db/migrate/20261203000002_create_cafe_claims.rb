# Dueños de lugares: solicitudes para reclamar un lugar (cafe_claims) y el dueño aprobado (cafes.owner_id),
# más los datos que el dueño puede editar.
class CreateCafeClaims < ActiveRecord::Migration[8.0]
  def change
    add_reference :cafes, :owner, foreign_key: { to_table: :users, on_delete: :nullify }
    add_column :cafes, :description, :string, limit: 300
    add_column :cafes, :website, :string, limit: 200
    add_column :cafes, :instagram, :string, limit: 60
    add_column :cafes, :phone, :string, limit: 30

    create_table :cafe_claims do |t|
      t.references :cafe, null: false, foreign_key: { on_delete: :cascade }
      t.references :user, null: false, foreign_key: { on_delete: :cascade }
      t.string :status, null: false, default: "pending", limit: 20
      t.string :role, null: false, limit: 30
      t.string :contact_phone, limit: 30
      t.string :message, limit: 500
      t.references :reviewed_by, foreign_key: { to_table: :users, on_delete: :nullify }
      t.datetime :reviewed_at
      t.string :reject_reason, limit: 500
      t.timestamps
    end
    # Un claim pendiente por usuario y lugar.
    add_index :cafe_claims, [ :user_id, :cafe_id ], unique: true, where: "status = 'pending'", name: "index_cafe_claims_one_pending"
    add_index :cafe_claims, [ :status, :id ]
  end
end
