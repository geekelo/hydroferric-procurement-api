module Api
  module V1
    class SessionsController < ApplicationController
      def create
        user_id = params.require(:userId).to_s
        user = Array(workspace.state["users"]).find { |item| item["id"] == user_id && item["active"] != false }
        unless user
          render json: { error: "That desk is not available." }, status: :unprocessable_entity
          return
        end

        ApiSession.where(user_external_id: user_id).delete_all
        session = ApiSession.create!(user_external_id: user_id)
        @current_session = session
        next_state = workspace.state.merge("sessionUserId" => user_id, "flash" => nil)
        workspace.replace!(next_state)

        render json: {
          token: session.token,
          user: user.slice("id", "name", "email", "role", "title", "department", "active", "privileges"),
          workspace: workspace_payload(next_state)
        }
      end

      def destroy
        require_session!
        return if performed?

        current_session.destroy!
        next_state = workspace.state.merge("sessionUserId" => nil, "flash" => nil)
        workspace.replace!(next_state)
        render json: { ok: true }
      end
    end
  end
end
