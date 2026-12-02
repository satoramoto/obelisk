import { Controller } from "@hotwired/stimulus"
import { mountPriceChart } from "obelisk/price_chart"

// The Price Chart's plot: TradingView's Lightweight Charts on the candles the widget writes into
// data-price-chart-candles-value (Widgets::PriceChart). The canvas is data-turbo-permanent, so the
// Desk's morph each second leaves it alone; a new reading changes the value, and the chart updates
// its last bars in place, keeping the person's zoom and scroll.
export default class extends Controller {
  static targets = ["canvas"]
  static values = { candles: String, view: String, sma: Number, decimals: Number }

  connect() {
    this.chart = mountPriceChart(this.element)
  }

  disconnect() {
    this.chart?.remove()
    this.chart = null
  }

  candlesValueChanged() {
    this.chart?.update()
  }
}
