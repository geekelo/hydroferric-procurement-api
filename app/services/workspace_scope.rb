# Limits the workspace JSON returned to the signed-in officer.
# Site admin, accounts and the MD receive every request and project.
class WorkspaceScope
  ALL_RECORDS = %w[admin finance management].freeze

  def self.for_user(state, user_id)
    new(state, user_id).call
  end

  def initialize(state, user_id)
    @state = state || {}
    @user = Array(@state["users"]).find { |item| item["id"] == user_id }
  end

  def call
    return strip_private_requests(@state) if @user.blank? || ALL_RECORDS.include?(@user["role"])

    requests = Array(@state["requests"]).select { |request| can_open?(request) }
    request_ids = requests.map { |request| request["id"] }.to_set
    project_ids = requestable_project_ids
    requests.each { |request| project_ids.add(request["projectId"]) }

    projects = Array(@state["projects"]).select { |project| project_ids.include?(project["id"]) }.map do |project|
      documents = Array(project["documents"]).select do |document|
        document["requestId"].blank? || request_ids.include?(document["requestId"])
      end
      project.merge("documents" => documents)
    end

    quotations = Array(@state["quotations"]).select { |item| request_ids.include?(item["requestId"]) }
    orders = Array(@state["orders"]).select { |item| request_ids.include?(item["requestId"]) }
    invoices = Array(@state["invoices"]).select { |item| request_ids.include?(item["requestId"]) }
    invoice_ids = invoices.map { |item| item["id"] }.to_set
    payments = Array(@state["payments"]).select do |item|
      invoice_ids.include?(item["invoiceId"]) || request_ids.include?(item["requestId"])
    end
    verifications = Array(@state["verifications"]).select do |item|
      request_ids.include?(item["requestId"]) || item["assigneeId"] == @user["id"]
    end

    strip_private_requests(@state.merge(
      "requests" => requests,
      "projects" => projects,
      "quotations" => quotations,
      "orders" => orders,
      "invoices" => invoices,
      "payments" => payments,
      "verifications" => verifications
    ))
  end

  private

  def strip_private_requests(payload)
    requests = Array(payload["requests"]).map do |request|
      next request unless request.is_a?(Hash)

      next_request = request
      unless %w[admin management].include?(@user&.[]("role"))
        next_request = next_request.except("flagRequests") if next_request.key?("flagRequests")
      end
      unless %w[admin management].include?(@user&.[]("role")) || next_request["requesterId"] == @user&.[]("id")
        next_request = next_request.except("editRequests") if next_request.key?("editRequests")
      end
      next_request
    end
    payload.merge("requests" => requests)
  end

  def can_open?(request)
    return true if request["requesterId"] == @user["id"]
    return true if owns_project?(request["projectId"])

    assigned?(request)
  end

  def assigned?(request)
    levels = Array(request.dig("approval", "levels")) + Array(request.dig("quoteApproval", "levels"))
    return true if levels.any? { |level| level["designatedUserId"] == @user["id"] || level["actorId"] == @user["id"] }

    Array(request["documentFlow"]).any? { |step| step["approverId"] == @user["id"] }
  end

  def owns_project?(project_id)
    Array(@state["projects"]).any? { |project| project["id"] == project_id && project["ownerId"] == @user["id"] }
  end

  def requestable_project_ids
    ids = Set.new
    own_request_projects = Array(@state["requests"]).select { |request| request["requesterId"] == @user["id"] }.map { |request| request["projectId"] }
    Array(@state["projects"]).each do |project|
      next unless project["id"] == "p-uncategorized" || project["uncategorized"] == true || project["ownerId"] == @user["id"] || own_request_projects.include?(project["id"]) || project["department"] == @user["department"]

      ids.add(project["id"])
    end
    ids
  end
end
