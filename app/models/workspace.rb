class Workspace < ApplicationRecord
  LEGACY_SHARED_STAGE_IDS = %w[quotation vendor_invoice po_waybill mobilization].freeze
  DEFAULT_DOCUMENT_FLOW = [
    {
      "id" => "request",
      "label" => "Request initiating documents",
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
    record
  end

  def self.seed_from_file
    path = Rails.root.join("db/seeds/workspace.json")
    return nil unless path.exist?

    JSON.parse(path.read)
  end

  def self.normalize_document_flow(flow)
    source = flow.is_a?(Array) && flow.any? ? flow : DEFAULT_DOCUMENT_FLOW
    steps = source.filter_map do |step|
      item = step.respond_to?(:stringify_keys) ? step.stringify_keys : {}
      id = item["id"].to_s.strip
      label = item["label"].to_s.strip
      next if id.blank? || label.blank? || LEGACY_SHARED_STAGE_IDS.include?(id)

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
        "decision" => decision,
        "decidedBy" => item["decidedBy"].to_s.strip.presence,
        "decidedAt" => item["decidedAt"].to_s.strip.presence,
        "decisionNote" => item["decisionNote"].to_s.strip
      }
    end
    steps.unshift(DEFAULT_DOCUMENT_FLOW.first.dup) unless steps.any? { |step| step["id"] == "request" }
    steps.presence || DEFAULT_DOCUMENT_FLOW.map(&:dup)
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
    replace!(self.class.seed_from_file || DomainEngine.seed_payload)
    normalize_document_flows!
  end

  def normalize_document_flows!
    next_state = state.deep_dup
    requests = Array(next_state["requests"])
    changed = false
    requests.each do |request|
      next_flow = self.class.normalize_document_flow(request["documentFlow"])
      next if request["documentFlow"] == next_flow

      request["documentFlow"] = next_flow
      changed = true
    end
    replace!(next_state) if changed
    changed
  end
end
