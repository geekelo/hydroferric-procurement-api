class ApiSession < ApplicationRecord
  before_validation :ensure_token, on: :create

  validates :token, :user_external_id, presence: true
  validates :token, uniqueness: true

  def touch_seen!
    update!(last_seen_at: Time.current)
  end

  private

  def ensure_token
    self.token ||= SecureRandom.hex(24)
    self.last_seen_at ||= Time.current
  end
end
