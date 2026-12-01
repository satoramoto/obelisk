import { Controller } from "@hotwired/stimulus"

const LINKS = ["none", "amber", "cyan", "violet", "lime"]

// The Desk's choices. Everything the person picks lives in the page's address (Desk::State reads it),
// so a click here only changes the address and asks the refresh controller to redraw now; the server
// draws the result. Also zooms the 1920 × 1080 Desk to fit the window.
//
//   a tab              <widget>-<tablist label>=<tab>     chart-interval=5m, book-venue=KR
//   a link dot         <widget>-link=<next group>          cycles none, amber, cyan, violet, lime
//   a watchlist row    group-<its link>=<symbol>           or watchlist-symbol when it is in none
//   a strip market     group-amber=<symbol>
export default class extends Controller {
  connect() {
    this.fit = () => {
      const zoom = Math.min(window.innerWidth / 1920, window.innerHeight / 1080)
      this.element.style.setProperty("--desk-zoom", String(Math.round(zoom * 1000) / 1000))
    }
    this.fit()
    window.addEventListener("resize", this.fit)
  }

  disconnect() {
    window.removeEventListener("resize", this.fit)
    clearTimeout(this.typing)
  }

  click(event) {
    const target = event.target
    const widget = target.closest("[data-widget]")?.dataset.widget
    const tab = target.closest(".ob-tab")
    if (tab && widget) return this.choose({ [`${widget}-${this.tablist(tab)}`]: tab.textContent })
    const dot = target.closest(".ob-link-dot")
    if (dot && widget) return this.relink(widget, dot)
    const row = target.closest(".ob-watchlist-row")
    if (row && widget) return this.pick(widget, row.querySelector(".ob-watchlist-row__symbol").textContent)
    const item = target.closest(".ob-ticker-item")
    if (item) return this.choose({ "group-amber": item.dataset.symbol })
  }

  search(event) {
    if (!event.target.matches(".ob-search__input")) return
    clearTimeout(this.typing)
    this.typing = setTimeout(() => this.choose({ "watchlist-q": event.target.value }), 200)
  }

  tablist(tab) {
    return tab.closest("[role=tablist]").getAttribute("aria-label").toLowerCase()
  }

  relink(widget, dot) {
    const next = LINKS[(LINKS.indexOf(dot.dataset.link) + 1) % LINKS.length]
    const symbol = dot.closest("[data-widget]").dataset.symbol
    this.choose({ [`${widget}-link`]: next, [`${widget}-symbol`]: next === "none" ? symbol : null })
  }

  pick(widget, symbol) {
    const link = this.element.querySelector(`[data-widget="${widget}"] .ob-link-dot`).dataset.link
    this.choose({ [link === "none" ? `${widget}-symbol` : `group-${link}`]: symbol })
  }

  choose(changes) {
    const url = new URL(location.href)
    for (const [key, value] of Object.entries(changes)) {
      if (value === null || value === undefined || value === "") url.searchParams.delete(key)
      else url.searchParams.set(key, value)
    }
    history.replaceState(history.state, "", url)
    this.element.dispatchEvent(new CustomEvent("refresh:now"))
  }
}
