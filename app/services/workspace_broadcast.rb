class WorkspaceBroadcast
  def self.call
    ActionCable.server.broadcast("workspace", { "type" => "workspace", "at" => Time.current.iso8601 })
  end
end
