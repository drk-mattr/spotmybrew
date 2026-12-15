# Una @mención en un texto: `subject` es el comentario, la calificación (nota) o el mensaje; `mentionable` es
# la persona o el lugar. Se guarda aparte para que el link siga sirviendo aunque la persona cambie de
# username. Solo se resuelven personas sin bloqueo de por medio con el autor (y no suspendidas).
class Mention < ApplicationRecord
  belongs_to :subject, polymorphic: true
  belongs_to :mentionable, polymorphic: true

  # Deja las menciones de `subject` iguales a los @ de `text` y regresa las nuevas.
  def self.sync!(subject, text, author:)
    handles = Handle.extract(text)
    targets = if handles.empty?
      []
    else
      users = User.without_blocks_with(author).where(username: handles).to_a
      cafes = Cafe.where(handle: handles).to_a
      (users.map { [ _1, _1.username.downcase ] } + cafes.map { [ _1, _1.handle ] })
    end

    existing = where(subject: subject).to_a
    keys = targets.map { |target, _| [ target.class.name, target.id ] }.to_set
    stale = existing.reject { keys.include?([ _1.mentionable_type, _1.mentionable_id ]) }
    where(id: stale.map(&:id)).delete_all if stale.any?

    existing_keys = existing.map { [ _1.mentionable_type, _1.mentionable_id ] }.to_set
    targets.filter_map do |target, handle|
      next if existing_keys.include?([ target.class.name, target.id ])

      create!(subject: subject, mentionable: target, handle: handle)
    end
  end

  # A quién avisar de estas menciones: la persona mencionada o el dueño del lugar mencionado.
  def self.recipients(mentions)
    mentions.filter_map do |mention|
      target = mention.mentionable
      target.is_a?(Cafe) ? target.owner : target
    end.uniq
  end
end
