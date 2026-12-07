# Consultas del chat que van por lote (no leídos, último mensaje) y los avisos en tiempo real por UserChannel.
module Chat
  extend self

  # Sin leer de `member`: después de su último leído, desde que entró, no suyos, no borrados y sin los de
  # usuarios que bloqueó o suspendidos. SQL sobre `alias_name` (fila de conversation_members) y `m` (messages).
  def unread_condition(alias_name, viewer)
    <<~SQL.squish
      m.conversation_id = #{alias_name}.conversation_id AND m.deleted_at IS NULL
      AND m.id > COALESCE(#{alias_name}.last_read_message_id, 0) AND m.created_at >= #{alias_name}.joined_at
      AND (m.user_id IS NULL OR (m.user_id <> #{alias_name}.user_id AND m.user_id NOT IN (#{Message.hidden_senders_sql(viewer)})))
    SQL
  end

  # { conversation_id => mensajes sin leer } de `viewer` en esas conversaciones.
  def unread_counts(viewer, conversation_ids)
    return {} if conversation_ids.empty?

    ConversationMember.where(user_id: viewer.id, conversation_id: conversation_ids)
      .joins("JOIN messages m ON #{unread_condition('conversation_members', viewer)}")
      .group(:conversation_id).count
  end

  # { "inbox" => n, "strangers" => n } conversaciones (activas) con algo sin leer.
  def unread_folders(viewer)
    counts = ConversationMember.active.where(user_id: viewer.id)
      .where("EXISTS (SELECT 1 FROM messages m WHERE #{unread_condition('conversation_members', viewer)})")
      .group(:folder).count
    ConversationMember::FOLDERS.index_with { counts.fetch(_1, 0) }
  end

  # { conversation_id => último mensaje que ve cada miembro } (uno por conversación, con LATERAL).
  def last_messages(viewer, members)
    return {} if members.empty?

    connection = Message.connection
    values = members.map { "(#{_1.conversation_id.to_i}, #{connection.quote(_1.joined_at)}::timestamp)" }.join(", ")
    messages = Message.find_by_sql(<<~SQL.squish)
      SELECT last.* FROM (VALUES #{values}) AS v(cid, joined)
      CROSS JOIN LATERAL (
        SELECT * FROM messages WHERE messages.conversation_id = v.cid AND messages.created_at >= v.joined
        AND (messages.user_id IS NULL OR messages.user_id NOT IN (#{Message.hidden_senders_sql(viewer)}))
        ORDER BY messages.id DESC LIMIT 1
      ) AS last
    SQL
    preload_messages(messages)
    messages.index_by(&:conversation_id)
  end

  def preload_messages(messages)
    ActiveRecord::Associations::Preloader.new(records: messages, associations: Message.with_includes.includes_values).call
    messages
  end

  # Ids (Set) de a quién sigue `viewer` (para las calificaciones compartidas de cuentas privadas, v10).
  def following_ids(viewer)
    return Set.new unless viewer

    Follow.where(follower_id: viewer.id).pluck(:followed_id).to_set
  end

  # Ids (Set) de los usuarios con bloqueo de por medio con `viewer` (para ocultar calificaciones compartidas).
  def blocked_both_ways(viewer)
    return Set.new unless viewer

    Block.where(blocker_id: viewer.id).pluck(:blocked_id).to_set + Block.where(blocked_id: viewer.id).pluck(:blocker_id)
  end

  # Mensaje nuevo (o borrado): a cada miembro activo que lo puede ver, con su vista de la conversación.
  # El push (en segundo plano) se encola primero si `notify`.
  def broadcast_message(message, notify:)
    MessagePushJob.perform_later(message.id) if notify
    message = preload_messages([ Message.find(message.id) ]).first
    message.conversation.active_members.includes(:conversation, user: { avatar_attachment: :blob }).each do |member|
      next if hidden_from?(member.user, message)

      as(member.user) do
        broadcast(member.user, type: "message", message: ApiJson.message(message, viewer: member.user),
          conversation: ApiJson.conversations([ member ], viewer: member.user).first)
      end
    end
  end

  # La conversación cambió (nombre, foto, miembros, silencio, bandeja): a sus miembros activos o a `users`.
  def broadcast_conversation(conversation, users: nil)
    members = conversation.active_members.includes(:conversation, :user)
    members = members.where(user_id: users.map(&:id)) if users
    members.each do |member|
      as(member.user) { broadcast(member.user, type: "conversation", conversation: ApiJson.conversations([ member ], viewer: member.user).first) }
    end
  end

  # Ya no estás en esa conversación (te saliste o te sacaron).
  def broadcast_removed(user, conversation)
    broadcast(user, type: "conversation_removed", conversation_id: conversation.id)
  end

  def broadcast_read(member)
    payload = { type: "read", conversation_id: member.conversation_id, user_id: member.user_id, message_id: member.last_read_message_id }
    User.where(id: ConversationMember.active.where(conversation_id: member.conversation_id).select(:user_id)).find_each do |user|
      broadcast(user, **payload)
    end
  end

  def broadcast_typing(member)
    payload = { type: "typing", conversation_id: member.conversation_id, user: ApiJson.user_summary(member.user) }
    ConversationMember.active.where(conversation_id: member.conversation_id).where.not(user_id: member.user_id)
      .includes(:user).find_each do |other|
      next if other.user.blocking?(member.user)

      broadcast(other.user, **payload)
    end
  end

  def broadcast(user, **payload)
    UserChannel.broadcast_to(user, payload)
  end

  private
    def hidden_from?(viewer, message)
      sender = message.user
      return false if sender.nil? || sender.id == viewer.id

      sender.banned? || viewer.blocking?(sender)
    end

    def as(user, &)
      I18n.with_locale(Locales.for_user(user), &)
    end
end
