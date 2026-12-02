class ReportMailer < ApplicationMailer
  # Aviso a moderación por cada reporte nuevo. Solo se manda si REPORTS_EMAIL está configurado.
  def created(report)
    @report = report
    @target = report.target
    host = ENV.fetch("APP_HOST", "spotmybrew.com")
    @link =
      case @target
      when Checkin then "https://#{host}/cafeterias/#{@target.cafe_id}"
      when User then "https://#{host}/u/#{@target.username}"
      end
    label = @target.is_a?(Checkin) ? "check-in ##{@target.id}" : "usuario @#{@target.username}"
    mail(to: ENV.fetch("REPORTS_EMAIL"), subject: "Reporte ##{report.id}: #{label} (#{report.reason})")
  end
end
