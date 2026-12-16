# Texto y destino de un aviso para el push, en el idioma actual (I18n.locale). nil si el aviso ya no
# tiene a qué apuntar (p. ej. el check-in se borró).
module NotificationCopy
  extend self

  COMMENT_PREVIEW = 60

  def message(notification)
    body = body(notification)
    return unless body

    recipient = notification.recipient
    Push::Message.new(
      title: I18n.t("push.title"),
      body: body,
      badge: recipient.badge_count,
      data: { notification_id: notification.id, kind: notification.kind, target: target(notification) }
    )
  end

  def body(notification)
    actor = handle(notification.actor)
    subject = notification.subject
    case [ notification.kind, subject ]
    in [ "follow", _ ] then I18n.t("push.follow", actor: actor)
    in [ "invite_joined", _ ] then I18n.t("push.invite_joined", actor: actor)
    in [ "follow_request", _ ] then I18n.t("push.follow_request", actor: actor)
    in [ "follow_accepted", _ ] then I18n.t("push.follow_accepted", actor: actor)
    in [ "like", Checkin ]
      key = subject.drink.present? ? "push.like" : "push.like_no_drink"
      I18n.t(key, actor: actor, drink: subject.drink, cafe: subject.cafe.name)
    in [ "comment", Comment ]
      I18n.t("push.comment", actor: actor, cafe: subject.checkin.cafe.name,
        text: subject.body.squish.truncate(COMMENT_PREVIEW, omission: "…"))
    in [ "repost", Checkin ] then I18n.t("push.repost", actor: actor, cafe: subject.cafe.name)
    in [ "friend_post", Checkin ]
      key = subject.drink.present? ? "push.friend_post" : "push.friend_post_no_drink"
      I18n.t(key, actor: actor, drink: subject.drink, cafe: subject.cafe.name, rating: rating(subject.rating))
    in [ "mention", Comment | Checkin ] then mention(notification, actor)
    in [ "claim", CafeClaim ]
      I18n.t(subject.status == "approved" ? "push.claim_approved" : "push.claim_rejected", cafe: subject.cafe.name)
    else nil
    end
  end

  # { type: "checkin"|"user"|"cafe", id | username } para abrir la pantalla correcta.
  def target(notification)
    subject = notification.subject
    case subject
    when Checkin then { type: "checkin", id: subject.id }
    when Comment then { type: "checkin", id: subject.checkin_id, comment_id: subject.id }
    when CafeClaim then { type: "cafe", id: subject.cafe_id }
    else { type: "user", id: notification.actor.id, username: notification.actor.username }
    end
  end

  private
    # "te mencionó" si mencionaron a quien recibe; si no, fue a un lugar suyo: "mencionó a Cafe Imelda".
    def mention(notification, actor)
      subject = notification.subject
      text = (subject.is_a?(Comment) ? subject.body : subject.note).to_s.squish.truncate(COMMENT_PREVIEW, omission: "…")
      return I18n.t("push.mention", actor: actor, text: text) if subject.mentions.exists?(mentionable: notification.recipient)

      place = subject.mentions.where(mentionable_type: "Cafe").includes(:mentionable).map(&:mentionable)
        .find { _1.owner_id == notification.recipient_id }
      place ? I18n.t("push.mention_place", actor: actor, place: place.name, text: text) : I18n.t("push.mention", actor: actor, text: text)
    end

    # Las traducciones ya ponen la "@".
    def handle(user)
      user.username || user.display_name.to_s
    end

    # 4.5 → "4.5", 4.0 → "4".
    def rating(value)
      value = value.to_f
      value == value.floor ? value.to_i.to_s : value.to_s
    end
end
