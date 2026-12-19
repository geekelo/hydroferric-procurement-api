# Keep existing demo data and sessions across deploys and Fly auto-stop restarts.
# Resetting here signed every desk out and returned "Sign in first." on the next save.
workspace = PasswordAuth.ensure_digests!(Workspace.instance!)
puts "Workspace ready with #{workspace.state.fetch('users', []).size} users."
