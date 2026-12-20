class ApplicationController < ActionController::API
  before_action :set_default_format

  private

  def set_default_format
    request.format = :json
  end

  def workspace
    @workspace ||= PasswordAuth.ensure_digests!(Workspace.instance!)
  end

  def current_session
    return @current_session if defined?(@current_session)

    token = bearer_token
    @current_session = token.present? ? ApiSession.find_by(token: token) : nil
    @current_session&.touch_seen!
    @current_session
  end

  def current_user_id
    current_session&.user_external_id
  end

  def require_session!
    return if current_session

    render json: { error: "Sign in first." }, status: :unauthorized
  end

  def bearer_token
    header = request.headers["Authorization"].to_s
    return header.delete_prefix("Bearer ").strip if header.start_with?("Bearer ")

    request.headers["X-Session-Token"].presence
  end

  def public_users(state = workspace.state)
    Array(state["users"]).select { |user| user["active"] != false }.map do |user|
      user.slice("id", "name", "email", "role", "title", "department", "active")
    end
  end

  def workspace_payload(state = workspace.state)
    scoped = WorkspaceScope.for_user(state.merge("sessionUserId" => current_user_id), current_user_id)
    PasswordAuth.sanitize_state(scoped)
  end
end
