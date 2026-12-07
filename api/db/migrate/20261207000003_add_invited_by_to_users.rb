# Invitar amigos (v8): quién te invitó (se guarda solo al crear la cuenta con `ref`).
class AddInvitedByToUsers < ActiveRecord::Migration[8.0]
  def change
    add_reference :users, :invited_by, foreign_key: { to_table: :users, on_delete: :nullify }, index: { where: "invited_by_id IS NOT NULL" }
  end
end
