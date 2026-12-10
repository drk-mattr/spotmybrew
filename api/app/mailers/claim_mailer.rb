class ClaimMailer < ApplicationMailer
  # Aviso a moderación por cada reclamo de lugar nuevo. Solo se manda si REPORTS_EMAIL está configurado.
  def created(claim)
    @claim = claim
    host = ENV.fetch("APP_HOST", "spotmybrew.com")
    @link = "https://#{host}/admin"
    @cafe_link = "https://#{host}/cafeterias/#{claim.cafe.slug}"
    mail(to: ENV.fetch("REPORTS_EMAIL"), subject: "Reclamo ##{claim.id}: #{claim.cafe.name} (@#{claim.user.username})")
  end
end
