module Api
  module V1
    class CommandsController < ApplicationController
      before_action :require_session!

      FORBIDDEN = %w[login logout restore reset-demo].freeze

      def create
        action = params.require(:command).to_unsafe_h
        type = action["type"].to_s
        if type.blank? || FORBIDDEN.include?(type)
          render json: { error: "That command is not available here." }, status: :unprocessable_entity
          return
        end

        if type == "save-user"
          action, password_error = prepare_user_password(action)
          if password_error
            render json: { error: password_error }, status: :unprocessable_entity
            return
          end
        end

        state = workspace.state.merge("sessionUserId" => current_user_id)
        begin
          next_state = DomainEngine.apply(state, action)
        rescue DomainEngine::Error => error
          render json: { error: error.message }, status: :unprocessable_entity
          return
        end

        next_state = next_state.merge("sessionUserId" => current_user_id)
        workspace.replace!(next_state)
        WorkspaceBroadcast.call
        render json: { workspace: workspace_payload(next_state) }
      end

      private

      def prepare_user_password(action)
        user = (action["user"] || {}).deep_stringify_keys
        password = user.delete("password").to_s
        existing = Array(workspace.state["users"]).find { |item| item["id"] == user["id"] }

        if user["id"].blank?
          return [ action, "A password of at least 8 characters is required." ] unless PasswordAuth.long_enough?(password)

          user["passwordDigest"] = PasswordAuth.digest(password)
        elsif password.present?
          return [ action, "A password of at least 8 characters is required." ] unless PasswordAuth.long_enough?(password)

          user["passwordDigest"] = PasswordAuth.digest(password)
        elsif existing
          user["passwordDigest"] = existing["passwordDigest"]
        end

        [ action.merge("user" => user), nil ]
      end
    end
  end
end
