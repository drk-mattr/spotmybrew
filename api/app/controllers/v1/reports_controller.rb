module V1
  class ReportsController < ApplicationController
    rate_limit to: 20, within: 1.hour, by: -> { Current.user&.id || request.remote_ip },
      with: -> { render json: { error: "Demasiados reportes. Intenta más tarde." }, status: :too_many_requests }

    # POST /v1/reports { target_type: "checkin"|"user", target_id, reason: spam|ofensivo|inapropiado|otro, details? }
    # Reportar dos veces lo mismo no duplica (regresa el mismo reporte).
    def create
      unless params[:target_type].to_s.in?(Report::TARGET_TYPES.keys)
        return render json: { error: "target_type debe ser checkin o user" }, status: :unprocessable_entity
      end

      target = Report.find_target(params[:target_type], params.require(:target_id))
      report = current_user.reports.find_by(target: target) ||
        current_user.reports.create!(target: target, reason: params[:reason].to_s, details: params[:details].to_s.strip.presence)
      render json: { id: report.id, reason: report.reason, created_at: report.created_at.iso8601 }, status: :created
    end
  end
end
