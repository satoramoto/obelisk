// The Price Chart's plot, live: TradingView's Lightweight Charts (Apache-2.0) on the candles the
// widget's markup carries. One module for both sides: Rails imports it through the importmap
// (price_chart_controller.js), the Storybook through Vite (src/components.tsx).
//
// It reads everything from the plot element the model writes (PriceChart.model.ts, its twin
// Widgets::PriceChart): data-price-chart-candles-value as [[time, open, high, low, close, volume]…],
// -view-value (symbol and interval), -sma-value and -decimals-value. The colours and fonts are the
// Desk's tokens, read from the CSS where the chart sits, so dark and light follow the theme.
import { CandlestickSeries, ColorType, CrosshairMode, HistogramSeries, LineSeries, LineStyle, createChart } from "lightweight-charts"

const VOLUME_SHARE = 0.12

/** Simple moving average of closes, as the model's sma(): none until `period` candles have closed. */
function averages(bars, period) {
  const out = []
  let sum = 0
  bars.forEach((bar, index) => {
    sum += bar.close
    if (index >= period) sum -= bars[index - period].close
    if (index >= period - 1) out.push({ time: bar.time, value: sum / period })
  })
  return out
}

/** "#25c08a" at `alpha` as rgba(), for the volume bars; any other colour is kept as it is. */
function translucent(color, alpha) {
  const hex = color.trim().match(/^#([0-9a-f]{3}|[0-9a-f]{6})$/i)
  if (!hex) return color
  const digits = hex[1].length === 3 ? [...hex[1]].map((d) => d + d).join("") : hex[1]
  const [r, g, b] = [0, 2, 4].map((at) => parseInt(digits.slice(at, at + 2), 16))
  return `rgba(${r}, ${g}, ${b}, ${alpha})`
}

function tokens(element) {
  const style = getComputedStyle(element)
  const token = (name) => style.getPropertyValue(name).trim()
  return {
    up: token("--market-up"), down: token("--market-down"), accent: token("--accent-default"),
    grid: token("--border-default"), text: token("--text-muted"), crosshair: token("--text-secondary"),
    raised: token("--bg-raised"), font: token("--font-mono"),
    // The canvas is zoomed back to 1 inside the zoomed Desk (PriceChart.css), so its text is scaled here.
    fontSize: Math.round(10 * Number(token("--desk-zoom") || 1) * 10) / 10,
  }
}

function chartOptions(t) {
  return {
    autoSize: true,
    layout: { background: { type: ColorType.Solid, color: "transparent" }, textColor: t.text, fontFamily: t.font, fontSize: t.fontSize },
    grid: { vertLines: { visible: false }, horzLines: { color: t.grid } },
    rightPriceScale: { borderColor: t.grid, scaleMargins: { top: 0.1, bottom: VOLUME_SHARE + 0.04 } },
    timeScale: { borderColor: t.grid, timeVisible: true, secondsVisible: false, rightOffset: 4 },
    crosshair: {
      mode: CrosshairMode.Normal,
      vertLine: { color: t.crosshair, labelBackgroundColor: t.raised, style: LineStyle.Dashed },
      horzLine: { color: t.crosshair, labelBackgroundColor: t.raised, style: LineStyle.Dashed },
    },
  }
}

function seriesOptions(t, decimals) {
  const priceFormat = { type: "price", precision: decimals, minMove: 1 / 10 ** decimals }
  return {
    candles: { upColor: t.up, downColor: t.down, wickUpColor: t.up, wickDownColor: t.down, borderVisible: false, priceFormat },
    sma: { color: t.accent, lineWidth: 2, priceLineVisible: false, lastValueVisible: false, crosshairMarkerVisible: false, priceFormat },
  }
}

/**
 * Draws the chart into the plot's canvas and returns { update, remove }. update() reads the plot's
 * data attributes again: a new market or interval redraws and fits; a newer reading of the same one
 * updates the last bars in place, so a person's zoom and scroll stay where they left them.
 */
export function mountPriceChart(plot) {
  const canvas = plot.querySelector("[data-price-chart-target~='canvas']") ?? plot
  let theme = tokens(plot)
  const chart = createChart(canvas, chartOptions(theme))
  const candles = chart.addSeries(CandlestickSeries, {})
  const volume = chart.addSeries(HistogramSeries, { priceScaleId: "", priceFormat: { type: "volume" }, priceLineVisible: false, lastValueVisible: false })
  volume.priceScale().applyOptions({ scaleMargins: { top: 1 - VOLUME_SHARE, bottom: 0 } })
  const sma = chart.addSeries(LineSeries, {})
  let shown = { view: null, bars: [], decimals: null, themeKey: null }

  const volumeBar = (bar) => ({ time: bar.time, value: bar.volume, color: translucent(bar.close >= bar.open ? theme.up : theme.down, 0.3) })

  function restyle(decimals) {
    const key = JSON.stringify(theme) + decimals
    if (key === shown.themeKey) return
    chart.applyOptions(chartOptions(theme))
    const options = seriesOptions(theme, decimals)
    candles.applyOptions(options.candles)
    sma.applyOptions(options.sma)
    volume.setData(shown.bars.map(volumeBar))
    shown.themeKey = key
  }

  function update() {
    const rows = JSON.parse(plot.dataset.priceChartCandlesValue || "[]")
    const bars = rows.map(([time, open, high, low, close, volume]) => ({ time, open, high, low, close, volume }))
    const view = plot.dataset.priceChartViewValue
    const period = Number(plot.dataset.priceChartSmaValue || 12)
    const decimals = Number(plot.dataset.priceChartDecimalsValue || 2)
    theme = tokens(plot)
    const from = view === shown.view ? newerFrom(shown.bars, bars) : -1
    if (from < 0) {
      candles.setData(bars)
      volume.setData(bars.map(volumeBar))
      sma.setData(averages(bars, period))
      shown = { ...shown, view, bars }
      chart.timeScale().fitContent()
    } else {
      bars.slice(from).forEach((bar) => { candles.update(bar); volume.update(volumeBar(bar)) })
      const kept = shown.bars.filter((bar) => bar.time < bars[from].time).concat(bars.slice(from))
      shown = { ...shown, bars: kept }
      averages(kept, period).slice(-(bars.length - from)).forEach((point) => sma.update(point))
    }
    restyle(decimals)
    shown.decimals = decimals
  }

  // A switch between dark and light (data-theme on an ancestor) recolours the chart at once.
  const themed = plot.closest("[data-theme]")
  const watcher = themed && new MutationObserver(() => { theme = tokens(plot); restyle(shown.decimals) })
  watcher?.observe(themed, { attributes: true, attributeFilter: ["data-theme"] })

  update()
  return { update, remove: () => { watcher?.disconnect(); chart.remove() } }
}

/**
 * Where `bars` starts being news to what is drawn: the index of the last bar drawn, so it and any
 * after it are updated in place. -1 when they do not follow on (nothing drawn, a gap, older data).
 */
function newerFrom(drawn, bars) {
  const last = drawn.at(-1)
  if (!last || bars.length === 0) return -1
  return bars.findIndex((bar) => bar.time === last.time)
}
