module V1
  module Admin
    class SummaryController < BaseController
      # GET /v1/admin/summary
      def show
        render json: {
          open_reports: Report.where(reviewed_at: nil).count,
          pending_claims: CafeClaim.pending.count,
          users: User.count,
          cafes: Cafe.count,
          checkins: Checkin.count,
          checkins_today: Checkin.where(created_at: Time.current.beginning_of_day..).count
        }
      end
    end
  end
end
