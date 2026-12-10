class ReportMailer < ApplicationMailer
  # Aviso a moderación por cada reporte nuevo. Solo se manda si REPORTS_EMAIL está configurado.
  def created(report)
    @report = report
    @target = report.target
    host = ENV.fetch("APP_HOST", "spotmybrew.com")
    @link =
      case @target
      when Checkin then "https://#{host}/cafeterias/#{@target.cafe.slug}?checkin=#{@target.public_id}"
      when Comment then "https://#{host}/cafeterias/#{@target.checkin.cafe.slug}?checkin=#{@target.checkin.public_id}"
      when User then "https://#{host}/u/#{@target.username}"
      else "https://#{host}/admin"
      end
    label =
      case @target
      when Checkin then "check-in ##{@target.id}"
      when Comment then "comentario ##{@target.id}"
      when Message then "mensaje ##{@target.id}"
      when Story then "story ##{@target.id}"
      else "usuario @#{@target.username}"
      end
    mail(to: ENV.fetch("REPORTS_EMAIL"), subject: "Reporte ##{report.id}: #{label} (#{report.reason})")
  end
end
