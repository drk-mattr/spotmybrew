# Aviso "friend_post" (uno por check-in y destinatario) a cada amigo (follow mutuo) del autor.
class FriendPostJob < ApplicationJob
  queue_as :default

  def perform(checkin_id)
    checkin = Checkin.includes(:user).find_by(id: checkin_id)
    return if checkin.nil? || checkin.user.banned?

    User.friends_of(checkin.user).not_banned.find_each do |friend|
      Notification.deliver(recipient: friend, actor: checkin.user, kind: "friend_post", subject: checkin, dedupe_window: nil)
    end
  end
end
