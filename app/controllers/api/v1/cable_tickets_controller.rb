module Api
  module V1
    class CableTicketsController < ApplicationController
      before_action :require_session!

      def create
        render json: { ticket: CableTicket.issue(current_user_id) }
      end
    end
  end
end
