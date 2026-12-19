# Keep existing demo data and sessions across deploys and Fly auto-stop restarts.
# Resetting here signed every desk out and returned "Sign in first." on the next save.
Workspace.instance!
puts "Workspace ready with #{Workspace.instance!.state.fetch('users', []).size} users."
