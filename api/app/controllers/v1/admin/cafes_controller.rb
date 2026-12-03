module V1
  module Admin
    class CafesController < BaseController
      # PATCH /v1/admin/cafes/:id { name, address, kind, lat, lng, description, website, instagram, phone }
      def update
        cafe = Cafe.find(params[:id])
        attrs = params.permit(:name, :address, :kind, :lat, :lng, :description, :website, :instagram, :phone)
        Cafe.transaction do
          cafe.update!(attrs)
          # El score usa el promedio de la ciudad y tipo: si cambia el tipo, se recalcula.
          cafe.recalculate_stats! if cafe.saved_change_to_kind?
          log!("update_cafe", cafe, changes: cafe.saved_changes.except("updated_at").transform_values { _1.map(&:to_s) })
        end
        render json: ApiJson.cafe(cafe, rank: cafe.rank, photo: cafe.latest_photo)
      end

      # DELETE /v1/admin/cafes/:id — el lugar con sus check-ins, bebidas, favoritos y reclamos.
      def destroy
        cafe = Cafe.find(params[:id])
        Cafe.transaction do
          log!("delete_cafe", cafe, name: cafe.name, address: cafe.address, place_id: cafe.google_place_id,
            checkins_count: cafe.checkins.count)
          cafe.destroy_with_content!
        end
        head :no_content
      end
    end
  end
end
