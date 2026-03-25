module Api
  module V1
    class UsersController < BaseController
      before_action :set_user, only: [:show]

      def index
        users = User.all
        render json: users
      end

      def show
        render json: @user
      end

      def create
        user = User.new(user_params)
        if user.save
          render json: user, status: :created
        else
          render_unprocessable(user)
        end
      end

      private

      def set_user
        @user = User.find(params[:id])
      rescue ActiveRecord::RecordNotFound
        render_not_found("User")
      end

      def user_params
        params.require(:user).permit(:name, :email, :max_capacity_allowed, :role)
      end
    end
  end
end
