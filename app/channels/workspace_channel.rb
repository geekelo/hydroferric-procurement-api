class WorkspaceChannel < ApplicationCable::Channel
  def subscribed
    stream_from "workspace"
  end
end
