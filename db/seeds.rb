Workspace.delete_all
ApiSession.delete_all
Workspace.instance!
puts "Workspace seeded with #{Workspace.instance!.state.fetch('users', []).size} users."
