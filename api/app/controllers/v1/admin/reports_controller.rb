module V1
  module Admin
    class ReportsController < BaseController
      ACTIONS = %w[dismiss remove ban].freeze

      # GET /v1/admin/reports?status=open|reviewed&before=<id>
      def index
        scope = params[:status] == "reviewed" ? Report.where.not(reviewed_at: nil) : Report.where(reviewed_at: nil)
        reports = admin_page(scope.includes(:target, reporter: { avatar_attachment: :blob }))
        preload_targets(reports)
        counts = Report.where(target_type: reports.map(&:target_type).uniq, target_id: reports.map(&:target_id).uniq)
          .group(:target_type, :target_id).count

        items = reports.map do |report|
          {
            id: report.id,
            reason: report.reason,
            details: report.details,
            created_at: report.created_at.iso8601,
            reviewed_at: report.reviewed_at&.iso8601,
            reporter: ApiJson.user(report.reporter),
            reports_count: counts.fetch([ report.target_type, report.target_id ], 0),
            target_type: Report::TARGET_TYPES.key(report.target_type),
            target: target_json(report)
          }
        end
        render json: { items: items, next_before: next_before(reports) }
      end

      # POST /v1/admin/reports/:id/review { action: dismiss|remove|ban }
      # Marca revisados todos los reportes abiertos del mismo target. remove borra el check-in o comentario
      # (si es un usuario, lo suspende); ban suspende al autor.
      def review
        report = Report.find(params[:id])
        # `action` choca con el parámetro de ruta de Rails: se lee del cuerpo (o del query string).
        action = request.request_parameters["action"] || request.query_parameters["action"]
        unless action.to_s.in?(ACTIONS)
          return render json: { error: I18n.t("api.review_action") }, status: :unprocessable_entity
        end

        target = report.target
        Report.transaction do
          Report.where(target_type: report.target_type, target_id: report.target_id, reviewed_at: nil)
            .update_all(reviewed_at: Time.current, updated_at: Time.current)
          log!("review_report", report, review: action, target_type: report.target_type, target_id: report.target_id)

          case [ action, target ]
          in [ "remove", Checkin ] then AdminAction.destroy_checkin!(current_user, target)
          in [ "remove", Comment ] then AdminAction.destroy_comment!(current_user, target)
          in [ "ban", Comment ] then AdminAction.ban!(current_user, target.user, report_id: report.id)
          in [ "remove" | "ban", User ] then AdminAction.ban!(current_user, target, report_id: report.id)
          in [ "ban", Checkin ] then AdminAction.ban!(current_user, target.user, report_id: report.id)
          in [ "remove", Message ] then AdminAction.delete_message!(current_user, target)
          in [ "ban", Message ] then target.user && AdminAction.ban!(current_user, target.user, report_id: report.id)
          in [ "remove", Story ] then AdminAction.destroy_story!(current_user, target)
          in [ "ban", Story ] then AdminAction.ban!(current_user, target.user, report_id: report.id)
          else nil # dismiss, o el contenido ya no existe
          end
        end
        render json: { ok: true }
      end

      private
        def preload_targets(reports)
          checkins = reports.filter_map { _1.target if _1.target.is_a?(Checkin) }
          users = reports.filter_map { _1.target if _1.target.is_a?(User) }
          comments = reports.filter_map { _1.target if _1.target.is_a?(Comment) }
          ActiveRecord::Associations::Preloader.new(records: comments, associations: { user: { avatar_attachment: :blob } }).call
          ActiveRecord::Associations::Preloader.new(records: checkins,
            associations: [ :cafe, { user: { avatar_attachment: :blob } }, { photo_attachment: :blob } ]).call
          ActiveRecord::Associations::Preloader.new(records: users, associations: { avatar_attachment: :blob }).call
          Chat.preload_messages(reports.filter_map { _1.target if _1.target.is_a?(Message) })
          ActiveRecord::Associations::Preloader.new(records: reports.filter_map { _1.target if _1.target.is_a?(Story) },
            associations: Story.with_includes.includes_values).call
        end

        def target_json(report)
          case report.target
          when Checkin then ApiJson.checkin(report.target)
          when User then ApiJson.admin_user(report.target)
          when Comment then ApiJson.comment(report.target).merge(checkin_id: report.target.checkin_id)
          # Solo los mensajes y stories reportados muestran su contenido a los admins.
          when Message then ApiJson.message(report.target)
          when Story then ApiJson.story(report.target, viewer: nil, admin: true)
          end
        end
    end
  end
end
