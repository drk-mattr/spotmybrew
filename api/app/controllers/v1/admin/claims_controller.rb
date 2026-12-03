module V1
  module Admin
    class ClaimsController < BaseController
      # GET /v1/admin/claims?status=pending|approved|rejected&before=<id>
      def index
        status = params[:status].to_s.presence_in(CafeClaim::STATUSES) || "pending"
        claims = admin_page(CafeClaim.where(status: status).includes(:cafe, user: { avatar_attachment: :blob }))
        render json: { items: claims.map { ApiJson.claim(_1, admin: true) }, next_before: next_before(claims) }
      end

      # POST /v1/admin/claims/:id/approve — el usuario queda como dueño y recibe un aviso.
      def approve
        claim = CafeClaim.find(params[:id])
        CafeClaim.transaction do
          claim.approve!(current_user)
          log!("approve_claim", claim, cafe_id: claim.cafe_id, user_id: claim.user_id)
        end
        render json: ApiJson.claim(claim, admin: true)
      end

      # POST /v1/admin/claims/:id/reject { reason? }
      def reject
        claim = CafeClaim.find(params[:id])
        CafeClaim.transaction do
          claim.reject!(current_user, reason: params[:reason].to_s)
          log!("reject_claim", claim, cafe_id: claim.cafe_id, user_id: claim.user_id, reason: claim.reject_reason)
        end
        render json: ApiJson.claim(claim, admin: true)
      end
    end
  end
end
