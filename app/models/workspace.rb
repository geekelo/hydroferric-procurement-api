class Workspace < ApplicationRecord
  validates :version, presence: true

  def self.instance!
    record = order(:id).first
    return record if record

    payload = seed_from_file || DomainEngine.seed_payload
    create!(payload: payload, version: payload["version"] || 1)
  end

  def self.seed_from_file
    path = Rails.root.join("db/seeds/workspace.json")
    return nil unless path.exist?

    JSON.parse(path.read)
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
  end
end
