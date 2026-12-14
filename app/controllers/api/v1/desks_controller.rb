module Api
  module V1
    class DesksController < ApplicationController
      def show
        render json: {
          users: public_users,
          sessionUserId: current_user_id
        }
      end
    end
  end
end
