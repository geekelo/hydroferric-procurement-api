module Api
  module V1
    class WorkspacesController < ApplicationController
      before_action :require_session!, only: %i[show update reset]

      def show
        state = workspace.state.merge("sessionUserId" => current_user_id, "flash" => nil)
        workspace.replace!(state) if workspace.state["sessionUserId"] != current_user_id
        render json: { workspace: workspace_payload(state) }
      end

      def update
        data = params.require(:workspace).to_unsafe_h
        unless data["version"].to_i == 1 && data["users"].is_a?(Array) && data["requests"].is_a?(Array) && data["policy"].is_a?(Hash)
          render json: { error: "That backup is not a Hydroferric workspace." }, status: :unprocessable_entity
          return
        end

        data = PasswordAuth.preserve_digests(data, workspace.state)
        data = data.merge("sessionUserId" => current_user_id, "flash" => { "tone" => "good", "text" => "Backup restored.", "focus" => nil })
        workspace.replace!(data)
        WorkspaceBroadcast.call
        render json: { workspace: workspace_payload(data) }
      end

      def reset
        workspace.reset_demo!
        PasswordAuth.ensure_digests!(workspace)
        next_state = workspace.state.merge("sessionUserId" => current_user_id, "flash" => { "tone" => "good", "text" => "Demonstration data restored.", "focus" => nil })
        workspace.replace!(next_state)
        WorkspaceBroadcast.call
        render json: { workspace: workspace_payload(next_state) }
      end
    end
  end
end
