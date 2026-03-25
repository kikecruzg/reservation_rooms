module Api
  module V1
    class BaseController < ApplicationController
      private

      def current_user
        return @current_user if defined?(@current_user)
        user_id = request.headers["X-User-Id"]
        @current_user = User.find_by(id: user_id)
      end

      def require_admin!
        unless current_user&.role == "admin"
          render json: { error: "Forbidden: admin access required" }, status: :forbidden
        end
      end

      def render_not_found(resource = "Record")
        render json: { error: "#{resource} not found" }, status: :not_found
      end

      def render_unprocessable(resource)
        render json: { errors: resource.errors.full_messages }, status: :unprocessable_content
      end
    end
  end
end
