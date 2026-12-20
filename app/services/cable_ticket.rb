class CableTicket
  TTL = 2.minutes
  STORE = {}
  MUTEX = Mutex.new

  def self.issue(user_id)
    ticket = SecureRandom.hex(24)
    MUTEX.synchronize do
      prune!
      STORE[ticket] = { user_id: user_id, expires_at: TTL.from_now }
    end
    ticket
  end

  def self.redeem(ticket)
    MUTEX.synchronize do
      prune!
      row = STORE[ticket.to_s]
      row && row[:expires_at] > Time.current ? row[:user_id] : nil
    end
  end

  def self.prune!
    now = Time.current
    STORE.delete_if { |_ticket, row| row[:expires_at] <= now }
  end
  private_class_method :prune!
end
