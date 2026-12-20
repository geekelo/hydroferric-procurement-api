Rails.application.routes.draw do
  get "up" => "rails/health#show", as: :rails_health_check
  mount ActionCable.server => "/cable"

  namespace :api do
    namespace :v1 do
      get "desks", to: "desks#show"
      resource :session, only: %i[create destroy]
      resource :workspace, only: %i[show update] do
        post :reset
      end
      resources :cable_tickets, only: %i[create]
      resources :commands, only: %i[create]
      resources :files, only: %i[create show] do
        member { get :download }
      end
    end
  end
end
