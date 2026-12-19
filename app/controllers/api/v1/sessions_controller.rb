module Api
  module V1
    class SessionsController < ApplicationController
      def create
        email = params.require(:email).to_s.strip.downcase
        password = params.require(:password).to_s
        user = Array(workspace.state["users"]).find do |item|
          item["email"].to_s.strip.downcase == email && item["active"] != false
        end

        unless user && PasswordAuth.matches?(user["passwordDigest"], password)
          render json: { error: "Email or password is incorrect." }, status: :unauthorized
          return
        end

        session = ApiSession.create!(user_external_id: user["id"])
        @current_session = session
        next_state = workspace.state.merge("sessionUserId" => user["id"], "flash" => nil)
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
