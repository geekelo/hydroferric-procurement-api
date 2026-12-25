class Workspace < ApplicationRecord
  LEGACY_SHARED_STAGE_IDS = %w[quotation vendor_invoice po_waybill mobilization].freeze
  DEFAULT_DOCUMENT_FLOW = [
    {
      "id" => "request",
      "label" => "Request Initiating Documents",
      "description" => "Documents that start this request.",
      "before" => "the request can be approved",
      "locked" => true
    }
  ].freeze

  validates :version, presence: true

  def self.instance!
    record = order(:id).first
    unless record
      payload = seed_from_file || DomainEngine.seed_payload
      record = create!(payload: payload, version: payload["version"] || 1)
    end
    record.normalize_document_flows!
    record.normalize_saved_requests!
    record.ensure_uncategorized_project!
    record.ensure_scheduled_request_payments!
    record.sweep_flagged_archive!
    record.sweep_closed_comment_archive!
    record
  end

  def self.seed_from_file
    path = Rails.root.join("db/seeds/workspace.json")
    return nil unless path.exist?

    JSON.parse(path.read)
  end

  def self.legacy_shared_flow?(flow)
    Array(flow).count do |step|
      item = step.respond_to?(:stringify_keys) ? step.stringify_keys : {}
      LEGACY_SHARED_STAGE_IDS.include?(item["id"].to_s.strip)
    end >= 2
  end

  def self.normalize_document_flow(flow)
    source = flow.is_a?(Array) ? flow : []
    drop_legacy = legacy_shared_flow?(source)
    steps = source.filter_map do |step|
      item = step.respond_to?(:stringify_keys) ? step.stringify_keys : {}
      id = item["id"].to_s.strip
      stored_label = item["label"].to_s.strip
      label = if id == "request" && (stored_label.blank? || stored_label == "Request initiating documents")
        "Request Initiating Documents"
      else
        stored_label
      end
      next if id.blank? || label.blank? || (drop_legacy && LEGACY_SHARED_STAGE_IDS.include?(id))

      before = item["before"].to_s.strip.presence || "the next action can proceed"
      stored_description = item["description"].to_s.strip
      description = if stored_description.present? && !(id == "request" && stored_description == "the request can be approved")
        stored_description
      else
        id == "request" ? "Documents that start this request." : before
      end
      decision = %w[approved rejected].include?(item["decision"]) ? item["decision"] : nil
      {
        "id" => id,
        "label" => label,
        "description" => description,
        "before" => before,
        "locked" => true,
        "approverId" => item["approverId"].to_s.strip.presence,
        "priorApproverIds" => Array(item["priorApproverIds"]).map { |id| id.to_s.strip }.reject(&:blank?).uniq,
        "decision" => decision,
        "decidedBy" => item["decidedBy"].to_s.strip.presence,
        "decidedAt" => item["decidedAt"].to_s.strip.presence,
        "decisionNote" => item["decisionNote"].to_s.strip,
        "flagged" => item["flagged"] == true,
        "flaggedBy" => item["flaggedBy"].to_s.strip.presence,
        "flaggedAt" => item["flaggedAt"].to_s.strip.presence,
        "flagNote" => item["flagNote"].to_s.strip
      }
    end
    steps
  end

  def state
    payload || {}
  end

  def replace!(next_payload)
    update!(payload: next_payload, version: next_payload["version"] || version || 1)
  end

  def apply_action!(action)
    next_state = DomainEngine.apply(state, action.deep_stringify_keys)
    replace!(next_state)
    next_state
  end

  def reset_demo!
    StoredFile.delete_all
    replace!(self.class.seed_from_file || DomainEngine.seed_payload)
    normalize_document_flows!
    normalize_saved_requests!
    ensure_uncategorized_project!
    sweep_flagged_archive!
    sweep_closed_comment_archive!
  end

  def sweep_flagged_archive!
    next_state = state.deep_dup
    requests = Array(next_state["requests"])
    projects = Array(next_state["projects"])
    changed = false
    cutoff = 30.days.ago
    requests.each do |request|
      next if request["archived"]

      times = []
      times << request["flaggedAt"] if request["flagged"] && request["flaggedAt"].present?
      Array(request["documentFlow"]).each do |step|
        times << step["flaggedAt"] if step["flagged"] && step["flaggedAt"].present?
      end
      project = projects.find { |item| item["id"] == request["projectId"] }
      Array(project && project["documents"]).each do |document|
        next unless document["requestId"] == request["id"] && document["flagged"] && document["flaggedAt"].present?

        times << document["flaggedAt"]
      end
      started = times.compact.min
      next if started.blank?

      flagged_at = Time.zone.parse(started.to_s) rescue nil
      next unless flagged_at && flagged_at <= cutoff

      request["archived"] = true
      request["archivedAt"] = Time.current.iso8601
      request["archivedBy"] = nil
      request["archiveNote"] = "Flagged for more than 30 days."
      changed = true
    end
    replace!(next_state) if changed
    changed
  end

  def sweep_closed_comment_archive!
    next_state = state.deep_dup
    changed = false
    cutoff = 30.days.ago
    Array(next_state["projects"]).each do |project|
      Array(project["documents"]).each do |document|
        Array(document["comments"]).each do |comment|
          next unless comment["resolved"] && !comment["hidden"] && !comment["archived"]

          closed_at = Time.zone.parse((comment["resolvedAt"] || comment["at"]).to_s) rescue nil
          next unless closed_at && closed_at <= cutoff

          comment["archived"] = true
          comment["archivedAt"] = Time.current.iso8601
          changed = true
        end
      end
    end
    replace!(next_state) if changed
    changed
  end

  def ensure_uncategorized_project!
    next_state = state.deep_dup
    projects = Array(next_state["projects"])
    existing = projects.find { |project| project["id"] == "p-uncategorized" || project["uncategorized"] == true }
    if existing
      return false if existing["id"] == "p-uncategorized" && existing["uncategorized"] == true && existing["name"] == "Uncategorized Requests"

      old_id = existing["id"]
      existing["id"] = "p-uncategorized"
      existing["name"] = "Uncategorized Requests"
      existing["code"] = existing["code"].presence || "UNCAT"
      existing["uncategorized"] = true
      Array(next_state["requests"]).each do |request|
        request["projectId"] = "p-uncategorized" if request["projectId"] == old_id
      end
    else
      admin = Array(next_state["users"]).find { |user| user["role"] == "admin" && user["active"] != false }
      projects.unshift(
        "id" => "p-uncategorized",
        "code" => "UNCAT",
        "name" => "Uncategorized Requests",
        "department" => "Administration",
        "ownerId" => admin&.[]("id").to_s,
        "budget" => 0,
        "site" => "",
        "paymentHold" => false,
        "status" => "active",
        "description" => "Requests stay here until they are filed against another project.",
        "startDate" => "",
        "endDate" => "",
        "milestones" => [],
        "updates" => [],
        "documents" => [],
        "uncategorized" => true
      )
      next_state["projects"] = projects
    end
    replace!(next_state)
    true
  end

  def ensure_scheduled_request_payments!
    next_state = DomainEngine.hydrate(state)
    return false if next_state.to_json == state.to_json

    replace!(next_state)
    true
  rescue DomainEngine::Error
    false
  end

  def normalize_saved_requests!
    next_state = state.deep_dup
    requests = Array(next_state["requests"])
    changed = false
    requests.each do |request|
      next unless request["status"] == "draft"

      request["status"] = "saved"
      changed = true
    end
    replace!(next_state) if changed
    changed
  end

  def normalize_document_flows!
    next_state = state.deep_dup
    requests = Array(next_state["requests"])
    changed = false
    requests.each do |request|
      next_flow = self.class.normalize_document_flow(request["documentFlow"])
      if unused_default_first_stage?(next_state, request, next_flow)
        next_flow = []
      end
      next if request["documentFlow"] == next_flow

      request["documentFlow"] = next_flow
      changed = true
    end
    replace!(next_state) if changed
    changed
  end

  def unused_default_first_stage?(state, request, flow)
    return false unless flow.is_a?(Array) && flow.length == 1

    step = flow.first
    return false unless step["id"].to_s == "request" && step["decision"].blank?

    project = Array(state["projects"]).find { |item| item["id"] == request["projectId"] }
    Array(project && project["documents"]).none? do |file|
      file["requestId"] == request["id"] && (file["category"].blank? || file["category"] == "request")
    end
  end
end
