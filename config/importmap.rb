# Pin npm packages by running ./bin/importmap

pin "application"
pin "@hotwired/turbo-rails", to: "turbo.min.js"
pin "@hotwired/stimulus", to: "stimulus.min.js"
pin "@hotwired/stimulus-loading", to: "stimulus-loading.js"
pin_all_from "app/javascript/controllers", under: "controllers"
# TradingView's Lightweight Charts (Apache-2.0), the standalone build from npm, for the Price Chart.
pin "lightweight-charts" # @5.3.0
# The Price Chart's live plot, shared with the Storybook (ui/src/live, on the asset path).
pin "obelisk/price_chart", to: "price_chart.js"
