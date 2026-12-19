require "bcrypt"

# Password checks for workspace users. Digests stay on the server payload
# and are stripped before any workspace JSON is returned to the browser.
class PasswordAuth
  DEMO_PASSWORD = "Hydroferric#2026"
  MIN_LENGTH = 8

  def self.digest(password)
    BCrypt::Password.create(password.to_s)
  end

  def self.matches?(digest, password)
    return false if digest.blank? || password.blank?

    BCrypt::Password.new(digest) == password.to_s
  rescue BCrypt::Errors::InvalidHash
    false
  end

  def self.long_enough?(password)
    password.to_s.length >= MIN_LENGTH
  end

  def self.ensure_digests!(workspace)
    state = workspace.state
    users = Array(state["users"])
    return workspace if users.all? { |user| user["passwordDigest"].present? }

    next_users = users.map do |user|
      next user if user["passwordDigest"].present?

      user.merge("passwordDigest" => digest(DEMO_PASSWORD))
    end
    workspace.replace!(state.merge("users" => next_users))
    workspace
  end

  def self.sanitize_state(state)
    users = Array(state["users"]).map { |user| user.except("passwordDigest", "password") }
    state.merge("users" => users)
  end

  def self.preserve_digests(incoming, existing)
    existing_by_id = Array(existing["users"]).index_by { |user| user["id"] }
    users = Array(incoming["users"]).map do |user|
      prior = existing_by_id[user["id"]]
      digest_value = user["passwordDigest"].presence || prior&.[]("passwordDigest")
      digest_value = digest(DEMO_PASSWORD) if digest_value.blank?
      user.except("password").merge("passwordDigest" => digest_value)
    end
    incoming.merge("users" => users)
  end
end
