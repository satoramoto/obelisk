Rails.application.routes.draw do
  # The query API: markets, tickers, the aggregated book, candles and the feeds (app/graphql).
  post "graphql", to: "graphql#execute"

  # Load balancers and uptime monitors: 200 when the app boots with no exceptions, else 500.
  get "up" => "rails/health#show", as: :rails_health_check

  # The installable app (docs/pwa.md): its manifest and a service worker that keeps only the shell.
  get "manifest" => "rails/pwa#manifest", as: :pwa_manifest
  get "service-worker" => "rails/pwa#service_worker", as: :pwa_service_worker

  # The Desk: every widget on the markets the feeds watch, live (DesksController).
  root "desks#show"
  post "backfill/priorities", to: "backfill_priorities#create"
  post "desktop_update", to: "desktop_updates#create"

  # The pair browser's Watch toggle (WatchesController): the feeds follow the watchlist.
  resources :watches, only: %i[create destroy], param: :pair, constraints: { pair: %r{[^/]+} }
end
