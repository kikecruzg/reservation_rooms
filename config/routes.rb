Rails.application.routes.draw do
  namespace :api do
    namespace :v1 do
      resources :reservations, only: [:index, :show, :create] do
        member do
          patch :cancel
        end
      end

      resources :rooms, only: [:index, :show, :create] do
        member do
          get :availability
        end
      end

      resources :users, only: [:index, :show, :create]
    end
  end
end
