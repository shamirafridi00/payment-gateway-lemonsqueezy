Rails.application.routes.draw do
  get "comments/create"
  get "comments/destroy"
  get "subscriptions/new"
  get "subscriptions/create"
  get "subscriptions/success"
  get "subscriptions/cancel"
  get "subscriptions/webhook"
  get "posts/index"
  get "posts/show"
  get "posts/new"
  get "posts/create"
  get "posts/edit"
  get "posts/update"
  get "posts/destroy"
  get "pages/home"
  get "pages/pricing"
  devise_for :users
  root "pages#home"
  get "pricing", to: "pages#pricing"
  # Define your application routes per the DSL in https://guides.rubyonrails.org/routing.html

  # Reveal health status on /up that returns 200 if the app boots with no exceptions, otherwise 500.
  # Can be used by load balancers and uptime monitors to verify that the app is live.
  get "up" => "rails/health#show", as: :rails_health_check

   # Render dynamic PWA files from app/views/pwa/* (remember to link manifest in application.html.erb)
   # get "manifest" => "rails/pwa#manifest", as: :pwa_manifest
   # get "service-worker" => "rails/pwa#service_worker", as: :pwa_service_worker

   # Defines the root path route ("/")
   # root "posts#index"
   resources :posts do
    resources :comments, only: [ :create, :destroy ]
  end

  resources :subscriptions, only: [ :new, :create ] do
    collection do
      get :success
      post :cancel
      post :webhook
    end
  end
end
