source "https://rubygems.org"

# Bundle edge Rails instead: gem "rails", github: "rails/rails", branch: "main"
gem "rails", "~> 8.1.4", ">= 8.1.4.1"
# The modern asset pipeline for Rails [https://github.com/rails/propshaft]
gem "propshaft"
# SQLite, the default database while Obelisk runs on a laptop (config/database.yml).
gem "sqlite3", ">= 2.1"
# PostgreSQL with TimescaleDB, the long-term store (docs/adr/0001-database.md), when OBELISK_DATABASE=postgres.
# Optional, so a laptop without libpq still bundles: `bundle config set --local with postgres` adds it.
group :postgres, optional: true do
  gem "pg", "~> 1.6"
end
# Use the Puma web server [https://github.com/puma/puma]
gem "puma", ">= 5.0"
# Use JavaScript with ESM import maps [https://github.com/rails/importmap-rails]
gem "importmap-rails"
# Hotwire's SPA-like page accelerator [https://turbo.hotwired.dev]
gem "turbo-rails"
# Hotwire's modest JavaScript framework [https://stimulus.hotwired.dev]
gem "stimulus-rails"

# Use Active Model has_secure_password [https://guides.rubyonrails.org/active_model_basics.html#securepassword]
# gem "bcrypt", "~> 3.1.7"

# Windows does not include zoneinfo files, so bundle the tzinfo-data gem
gem "tzinfo-data", platforms: %i[windows jruby]

# Use the database-backed adapters for Rails.cache, Active Job, and Action Cable
gem "solid_cable"
gem "solid_cache"
gem "solid_queue"

# Reduces boot times through caching; required in config/boot.rb
gem "bootsnap", require: false

# The feeds process (bin/feeds): one reactor, each exchange's WebSocket a fiber in it, as opal's Vast
# processes run theirs. The WebSocket client is ours (app/models/web_socket), on the standard library's
# sockets, which yield to the reactor while they wait; so no websocket or HTTP gem.
gem "async", "~> 2.24"

# The query API the market view and agents read the market through (app/graphql), as in opal.
gem "graphql", "~> 2.6"

group :development, :test do
  # See https://guides.rubyonrails.org/debugging_rails_applications.html#debugging-with-the-debug-gem
  gem "debug", platforms: %i[mri windows], require: "debug/prelude"

  # The checks in bin/ci (AGENTS.md, "Checks only tighten"): the community Ruby and Rails style
  # guides, and security warnings.
  gem "brakeman", require: false
  gem "rubocop", require: false
  gem "rubocop-minitest", require: false
  gem "rubocop-rails", require: false
end
