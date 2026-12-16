# Textos donde se puede mencionar con @ (comentarios, nota de la calificación, mensajes). Quien lo incluye
# define `mention_text` y `mention_author`, y opcionalmente `notify_mentions(new_mentions)`.
module Mentionable
  extend ActiveSupport::Concern

  included do
    has_many :mentions, as: :subject, dependent: :delete_all
  end

  private
    def sync_mentions
      created = Mention.sync!(self, mention_text, author: mention_author)
      notify_mentions(created) if created.any?
    end

    def notify_mentions(_mentions); end
end
