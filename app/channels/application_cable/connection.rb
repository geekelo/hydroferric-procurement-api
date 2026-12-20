module ApplicationCable
  class Connection < ActionCable::Connection::Base
    identified_by :current_user_id

    def connect
      self.current_user_id = CableTicket.redeem(request.params[:ticket])
      reject_unauthorized_connection if current_user_id.blank?
    end
  end
end
