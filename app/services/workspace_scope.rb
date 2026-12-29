# Limits the workspace JSON returned to the signed-in officer.
# Site admin, accounts and the MD receive every request and project.
# Other officers receive requests they created or are OIC for, plus assigned
# requests in full, and a view-only list of the other requests on projects they can open.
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
    return strip_private_requests(own_inbox(@state)) if @user.blank? || ALL_RECORDS.include?(@user["role"])

    openable = Array(@state["requests"]).select { |request| can_open?(request) }
    request_ids = openable.map { |request| request["id"] }.to_set
    visible_ids = visible_project_ids
    project_ids = requestable_project_ids
    openable.each { |request| project_ids.add(request["projectId"]) }
    visible_ids.each { |id| project_ids.add(id) }

    listed = Array(@state["requests"]).select do |request|
      visible_ids.include?(request["projectId"]) && !request_ids.include?(request["id"])
    end.map { |request| listed_request(request) }
    requests = openable + listed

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

    strip_private_requests(own_inbox(@state.merge(
      "requests" => requests,
      "projects" => projects,
      "quotations" => quotations,
      "orders" => orders,
      "invoices" => invoices,
      "payments" => payments,
      "verifications" => verifications
    )))
  end

  private

  def own_inbox(payload)
    return payload if @user.blank?

    payload.merge(
      "dismissals" => Array(payload["dismissals"]).select { |item| item["userId"] == @user["id"] }
    )
  end

  def strip_private_requests(payload)
    requests = Array(payload["requests"]).map do |request|
      next request unless request.is_a?(Hash)

      next_request = request
      unless %w[admin management].include?(@user&.[]("role"))
        next_request = next_request.except("flagRequests") if next_request.key?("flagRequests")
      end
      unless %w[admin management].include?(@user&.[]("role")) || party?(next_request)
        next_request = next_request.except("editRequests") if next_request.key?("editRequests")
      end
      next_request
    end
    payload.merge("requests" => requests)
  end

  def can_open?(request)
    return true if party?(request)

    assigned?(request)
  end

  def officer_id(request)
    request["oicId"].presence || request["requesterId"]
  end

  def party?(request)
    request["requesterId"] == @user["id"] || officer_id(request) == @user["id"]
  end

  def listed_request(request)
    {
      "id" => request["id"],
      "number" => request["number"],
      "title" => request["title"],
      "projectId" => request["projectId"],
      "requesterId" => request["requesterId"],
      "oicId" => officer_id(request),
      "department" => request["department"],
      "status" => request["status"],
      "operationalStatus" => request["operationalStatus"],
      "closeOutcome" => request["closeOutcome"],
      "closed" => request["closed"],
      "urgency" => request["urgency"],
      "vessel" => request["vessel"],
      "createdAt" => request["createdAt"],
      "updatedAt" => request["updatedAt"],
      "archived" => request["archived"],
      "flagged" => request["flagged"],
      "items" => request["items"] || [],
      "listedOnly" => true
    }
  end

  def visible_project_ids
    ids = Set.new
    own_request_projects = Array(@state["requests"]).select { |request| party?(request) }.map { |request| request["projectId"] }
    Array(@state["projects"]).each do |project|
      next unless project["ownerId"] == @user["id"] || own_request_projects.include?(project["id"])

      ids.add(project["id"])
    end
    ids
  end

  def assigned?(request)
    levels = Array(request.dig("approval", "levels")) + Array(request.dig("quoteApproval", "levels"))
    return true if levels.any? { |level| level["designatedUserId"] == @user["id"] || level["actorId"] == @user["id"] }

    Array(request["documentFlow"]).any? { |step| step["approverId"] == @user["id"] }
  end

  def requestable_project_ids
    ids = Set.new
    own_request_projects = Array(@state["requests"]).select { |request| party?(request) }.map { |request| request["projectId"] }
    Array(@state["projects"]).each do |project|
      next unless project["id"] == "p-uncategorized" || project["uncategorized"] == true || project["ownerId"] == @user["id"] || own_request_projects.include?(project["id"]) || project["department"] == @user["department"]

      ids.add(project["id"])
    end
    ids
  end
end
