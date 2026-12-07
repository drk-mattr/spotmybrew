# "No me sugieras a esta persona": no vuelve a salir en las sugerencias durante 90 días.
class SuggestionDismissal < ApplicationRecord
  WINDOW = 90.days

  belongs_to :user
  belongs_to :dismissed_user, class_name: "User"

  scope :active, -> { where(created_at: WINDOW.ago..) }

  # Idempotente: descartar otra vez reinicia los 90 días.
  def self.dismiss!(user, other)
    upsert({ user_id: user.id, dismissed_user_id: other.id, created_at: Time.current }, unique_by: %i[user_id dismissed_user_id])
  end
end
