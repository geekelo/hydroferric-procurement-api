# Load password helpers at boot so the first request cannot deadlock on autoload.
require Rails.root.join("app/services/password_auth")
