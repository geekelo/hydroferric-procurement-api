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

        state = workspace.state.merge("sessionUserId" => current_user_id)
        begin
          next_state = DomainEngine.apply(state, action)
        rescue DomainEngine::Error => error
          render json: { error: error.message }, status: :unprocessable_entity
          return
        end

        next_state = next_state.merge("sessionUserId" => current_user_id)
        workspace.replace!(next_state)
        render json: { workspace: workspace_payload(next_state) }
      end
    end
  end
end
