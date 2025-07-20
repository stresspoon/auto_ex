Rails.application.routes.draw do
  # Define your application routes per the DSL in https://guides.rubyonrails.org/routing.html

  # Health check endpoint
  get "up" => "rails/health#show", as: :rails_health_check

  # Render dynamic PWA files from app/views/pwa/*
  get "manifest" => "rails/pwa#manifest", as: :pwa_manifest
  get "service-worker" => "rails/pwa#service_worker", as: :pwa_service_worker

  # Defines the root path route ("/")
  root "campaigns#index"

  resources :campaigns do
    member do
      patch :toggle_active
      post :test_email
      post :refresh
    end
  end
  
  # 발송자 설정 업데이트
  patch 'update_sender_settings', to: 'campaigns#update_sender_settings'

  namespace :api do
    namespace :v1 do
      resources :campaigns, only: [:index]
    end
  end
end
