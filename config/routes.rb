Rails.application.routes.draw do
  # Health endpoint — kamal-proxy's default deploy healthcheck hits /up.
  # Rails 8's built-in health controller (Railties); the API-only scaffold
  # omitted the route, which would hang every deploy on the health gate.
  get "up", to: "rails/health#show", as: :rails_health_up

  # ActiveStorage routes must be mounted explicitly in API-only mode
  scope :rails do
    scope :active_storage do
      # Authenticated replacement for the engine's `rails_direct_uploads`
      # route (POST /rails/active_storage/direct_uploads), which is anonymous.
      # App routes are matched before engine routes, so this shadows it.
      post "direct_uploads",
        to: "direct_uploads#create",
        as: :rails_active_storage_direct_uploads
      get "representations/:variation_key/:encoded_key/:filename",
        to: "active_storage/representations/redirect#show",
        as: :rails_active_storage_representation
      get "blobs/redirect/:signed_id/*filename",
        to: "active_storage/blobs/redirect#show",
        as: :rails_active_storage_blob
      get "disk/:encoded_key/*filename",
        to: "active_storage/disk#show",
        as: :rails_active_storage_disk
    end
  end

  namespace :api do
    namespace :v1 do
      # Authentication endpoints
      post "login", to: "sessions#create"
      delete "logout", to: "sessions#destroy"

      # ActiveStorage direct-upload helper: exchange a blob reference for
      # signed_id + URL after the browser PUT the bytes to storage
      post "uploads/create_blob", to: "uploads#create_blob"

      # Email newsletter subscriptions (public; double opt-in)
      post "subscriptions", to: "subscriptions#create"
      get  "subscriptions/confirm", to: "subscriptions#confirm"
      post "subscriptions/unsubscribe", to: "subscriptions#unsubscribe"

      # Resource endpoints
      resources :posts, only: [ :index, :show, :create, :update, :destroy ], param: :slug do
        member do
          post :send_newsletter
        end
      end
      resources :categories, only: [ :index, :show, :create, :update, :destroy ], param: :slug
      resources :tags, only: [ :index, :show, :create, :update, :destroy ], param: :slug
      resources :pages, only: [ :show, :update ], param: :slug
    end
  end
end
