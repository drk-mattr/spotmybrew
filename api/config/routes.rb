Rails.application.routes.draw do
  get "up" => "rails/health#show", as: :rails_health_check

  # Chat en tiempo real (v7): wss://api.spotmybrew.com/cable?token=<token de sesión>.
  mount ActionCable.server => "/cable"

  namespace :v1, defaults: { format: :json } do
    post "auth/code", to: "auth#code"
    post "auth/verify", to: "auth#verify"
    delete "auth/session", to: "auth#destroy"

    resource :me, only: %i[show update destroy], controller: "me"
    get "me/settings", to: "settings#show"
    patch "me/settings", to: "settings#update"
    get "locales", to: "locales#index"
    resources :devices, only: %i[create destroy], param: :token, constraints: { token: %r{[^/]+} }
    get "me/favorites", to: "favorites#index"
    # Cuenta privada y bloqueados (v10)
    get "me/blocks", to: "blocks#index"
    resources :follow_requests, only: %i[index destroy], path: "me/follow_requests", controller: "follow_requests" do
      post :approve, on: :member
      post :decline, on: :member
    end
    get "feed", to: "feed#index"

    get "places/nearby", to: "places#nearby"
    get "places/search", to: "places#search"

    resources :cafes, only: %i[show create update] do
      get :top, on: :collection
      get :map, on: :collection
      post :from_place, on: :collection
      get :checkins, on: :member
      post :claim, on: :member
      resources :drinks, only: %i[index create]
      resource :favorite, only: %i[create destroy]
    end

    get "drinks/search", to: "drinks#search"
    get "drinks/suggest", to: "drinks#suggest"
    resources :drinks, only: [] do
      resource :favorite, only: %i[create destroy]
    end

    resources :checkins, only: %i[show create update destroy] do
      resource :like, only: %i[create destroy]
      get :likes, on: :member, to: "likes#index"
      resource :repost, only: %i[create destroy]
      resources :comments, only: %i[index create]
      post :share, on: :member, to: "shares#create"
    end
    resources :comments, only: %i[update destroy]

    # Acortador (spotmybrew.com/s/<code>) con conteo de clics.
    resources :links, only: :create
    post "links/:code/open", to: "links#open", constraints: { code: /[A-Za-z0-9]+/ }
    resources :uploads, only: :create
    resources :reports, only: :create

    # Chat (v7)
    resources :conversations, only: %i[index show create update] do
      get :unread_count, on: :collection
      post :read, on: :member
      resources :members, only: %i[create destroy], param: :username, controller: "conversation_members",
        constraints: { username: %r{[^/]+} }
      resources :messages, only: %i[index create]
    end
    resources :messages, only: :destroy

    # Stories (v7, solo con sesión)
    get "me/stories/archive", to: "stories#archive"
    resources :stories, only: %i[index show create destroy] do
      post :view, on: :member
      get :viewers, on: :member
      post :reply, on: :member
    end

    # Destacadas (v8, solo con sesión)
    patch "me/highlights/order", to: "highlights#reorder"
    resources :highlights, only: %i[show create update destroy]

    # Sugerencias de gente a seguir (v8)
    get "suggestions", to: "suggestions#index"
    post "suggestions/:username/dismiss", to: "suggestions#dismiss", constraints: { username: %r{[^/]+} }

    # Avisos de lugares cerca (v9, solo con sesión)
    get "nearby/watchlist", to: "nearby#watchlist"

    get "notifications", to: "notifications#index"
    get "notifications/unread_count", to: "notifications#unread_count"
    post "notifications/read", to: "notifications#mark_read"
    delete "notifications", to: "notifications#destroy_all"
    resources :notifications, only: :destroy

    namespace :admin do
      get "summary", to: "summary#show"
      resources :reports, only: :index do
        post :review, on: :member
      end
      resources :checkins, only: :destroy
      resources :highlights, only: :destroy
      resources :cafes, only: %i[update destroy]
      resources :users, only: %i[index destroy], param: :username do
        resource :ban, only: %i[create destroy]
      end
      resources :claims, only: :index do
        post :approve, on: :member
        post :reject, on: :member
      end
    end

    # Panel del superadmin (solo web). Todo responde 404 si no eres superadmin.
    namespace :superadmin do
      get "overview", to: "overview#show"
      get "links", to: "links#index"
      get "links/:code", to: "links#show", constraints: { code: /[A-Za-z0-9]+/ }
      post "push_test", to: "actions#push_test"
      post "users/:id/admin", to: "actions#grant_admin"
      delete "users/:id/admin", to: "actions#revoke_admin"
      delete "sessions/:id", to: "actions#destroy_session"
      delete "comments/:id", to: "actions#destroy_comment"
      get "users/:id", to: "tables#user", constraints: { id: /\d+/ }
      get ":table", to: "tables#index", constraints: { table: /[a-z_]+/ }
    end

    get "mentions/suggestions", to: "mentions#suggestions"

    # Antes de `resources :users` para que "search" no se lea como username.
    get "users/search", to: "users#search"

    resources :users, only: :show, param: :username do
      get :checkins, on: :member
      get :stories, on: :member
      get :highlights, on: :member, to: "highlights#index"
      get :followers, on: :member
      get :following, on: :member
      resource :follower, only: :destroy
      resource :follow, only: %i[create destroy]
      resource :block, only: %i[create destroy]
    end
  end
end
