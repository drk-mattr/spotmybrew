module V1
  # Chat (v7): bandeja (inbox) y Desconocidos (strangers), conversaciones directas y de grupo.
  class ConversationsController < ApplicationController
    PAGE_SIZE = 20

    rescue_from Conversation::NotAllowed, with: ->(e) { render json: { error: e.message }, status: :unprocessable_entity }

    # GET /v1/conversations?folder=inbox|strangers&cursor= → { items, next_cursor }, la más reciente primero.
    # Solo las que tienen algo que ver desde que entraste (un direct recién creado sin mensajes no sale).
    def index
      folder = params[:folder].to_s.presence_in(ConversationMember::FOLDERS) || "inbox"
      scope = current_user.conversation_members.active.where(folder: folder).joins(:conversation).includes(:conversation)
        .where("conversations.last_message_at >= conversation_members.joined_at")
      if (cursor = parse_cursor(params[:cursor]))
        scope = scope.where("(conversations.last_message_at, conversations.id) < (?, ?)", *cursor)
      end
      members = scope.order("conversations.last_message_at DESC, conversations.id DESC").limit(PAGE_SIZE).to_a

      last = members.last&.conversation
      render json: {
        items: ApiJson.conversations(members, viewer: current_user),
        next_cursor: members.size == PAGE_SIZE ? "#{(last.last_message_at.to_r * 1_000_000).to_i}_#{last.id}" : nil
      }
    end

    # GET /v1/conversations/unread_count → { inbox, strangers } (conversaciones con mensajes sin leer).
    def unread_count
      render json: Chat.unread_folders(current_user)
    end

    # GET /v1/conversations/:id — con todos los miembros activos (tú incluido) y su rol.
    def show
      render_conversation(find_member)
    end

    # POST /v1/conversations { user_ids: [..], title? } — 1 persona = direct (la existente o una nueva);
    # 2+ = grupo nuevo (tú eres admin). 422 si hay bloqueo, alguien está suspendido o pasan de 50.
    def create
      ids = Array(params[:user_ids]).map(&:to_i).uniq - [ current_user.id ]
      return error(I18n.t("api.conversation_users_required")) if ids.empty?
      return error(I18n.t("api.too_many_members", count: Conversation::MAX_MEMBERS)) if ids.size + 1 > Conversation::MAX_MEMBERS

      users = User.where(id: ids).to_a
      return error(I18n.t("api.cannot_message")) if users.size != ids.size

      if users.one?
        existed = Conversation.exists?(direct_key: Conversation.direct_key(current_user, users.first))
        conversation = Conversation.direct_between!(current_user, users.first)
        render_conversation(conversation.member_for(current_user), status: existed ? :ok : :created)
      else
        conversation = Conversation.create_group!(current_user, users, title: params[:title])
        render_conversation(conversation.member_for(current_user), status: :created)
      end
    end

    # PATCH /v1/conversations/:id { title?, avatar? (signed_id | null), muted? (bool), folder?: "inbox" }
    # title y avatar: solo grupos y solo admins.
    def update
      member = find_member
      conversation = member.conversation
      muted = ActiveModel::Type::Boolean.new.cast(params[:muted]) if params.key?(:muted)
      return error(I18n.t("api.invalid_setting", key: "muted")) if params.key?(:muted) && muted.nil?
      return error(I18n.t("api.invalid_folder")) if params.key?(:folder) && params[:folder] != "inbox"

      Conversation.transaction do
        conversation.rename!(current_user, params[:title]) if params.key?(:title)
        conversation.change_avatar!(current_user, params[:avatar]) if params.key?(:avatar)
        member.mute!(muted) if params.key?(:muted)
        member.update!(folder: "inbox") if params.key?(:folder)
      end
      Chat.broadcast_conversation(conversation, users: [ current_user ]) if params.key?(:muted) || params.key?(:folder)
      render_conversation(member.reload)
    end

    # POST /v1/conversations/:id/read { message_id? } — marca leído hasta ese mensaje (sin message_id: el último).
    # → { conversation_id, message_id, unread: { inbox, strangers } }
    def read
      member = find_member
      messages = member.conversation.messages
      messages = messages.where(id: ..params[:message_id].to_i) if params[:message_id].present?
      last_id = messages.maximum(:id)
      if last_id && (member.last_read_message_id.nil? || last_id > member.last_read_message_id)
        member.mark_read!(last_id)
        Chat.broadcast_read(member)
      end
      render json: { conversation_id: member.conversation_id, message_id: member.last_read_message_id, unread: Chat.unread_folders(current_user) }
    end

    private
      def find_member
        current_user.conversation_members.active.includes(:conversation).find_by!(conversation_id: params[:id])
      end

      def render_conversation(member, status: :ok)
        render json: ApiJson.conversations([ member ], viewer: current_user, all_members: true).first, status: status
      end

      # "<microsegundos>_<id>" → [Time, id]
      def parse_cursor(value)
        micros, id = value.to_s.match(/\A(\d{1,20})_(\d{1,20})\z/)&.captures
        [ Time.at(Rational(micros.to_i, 1_000_000)).utc, id.to_i ] if micros
      end

      def error(message)
        render json: { error: message }, status: :unprocessable_entity
      end
  end
end
