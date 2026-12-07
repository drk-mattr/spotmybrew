module V1
  module Admin
    class HighlightsController < BaseController
      # DELETE /v1/admin/highlights/:id — borra la destacada (no sus stories) y lo anota (delete_highlight).
      def destroy
        AdminAction.destroy_highlight!(current_user, Highlight.find(params[:id]))
        head :no_content
      end
    end
  end
end
