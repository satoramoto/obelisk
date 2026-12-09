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
//   a layout tab       layout=Arbitrage                    the App Bar's layouts; Desk is the default
//   a search box       <widget>-q=<text>                   watchlist-q=sol, browse-q=sol
//   the + on Watchlist browse=open                          opens the pair browser; Done closes it
//   a header's Expand  expand=<widget>                      fills the Desk with it; again, or Esc, restores
//   a header's More    menu=<widget>                        opens its menu (so does the symbol chip); any
//                                                          other click, or Esc, closes it
//   a menu's market    as a watchlist row                   a menu's link group: <widget>-link=<group>
//
// The pair browser's Watch toggle is the one click that writes: it asks /watches to watch or stop
// watching the pair, then redraws. The feeds follow the watchlist on their own.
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
    if (target.closest(".ob-markov__guide-trigger")) {
      event.preventDefault()
      return this.choose({ "markov-guide": this.param("markov-guide") === "open" ? null : "open" })
    }
    if (target.closest(".ob-backfill__trigger")) {
      event.preventDefault()
      return this.choose({ backfill: this.param("backfill") === "open" ? null : "open" })
    }
    if (target.closest(".ob-backfill")) return
    const updateButton = target.closest(".ob-update-button")
    if (updateButton && !updateButton.disabled) return this.checkUpdate()
    const widget = target.closest("[data-widget]")?.dataset.widget
    const layout = target.closest(".ob-app-bar__layouts .ob-tab")
    if (layout) return this.choose({ layout: layout.textContent === "Desk" ? null : layout.textContent, expand: null })
    const command = target.closest("[data-command]")
    if (command && widget) return this.toggle(command.dataset.command === "expand" ? "expand" : "menu", widget)
    const group = target.closest(".ob-panel-menu__link")
    if (group && widget) return this.relink(widget, group.dataset.link)
    const market = target.closest(".ob-panel-menu__market")
    if (market && widget) return this.pick(widget, market.dataset.symbol)
    const comparison = target.closest("[data-markov-asset]")
    if (comparison) return this.choose({ "markov-asset": comparison.dataset.markovAsset, "markov-benchmark": comparison.dataset.markovBenchmark })
    const historyPage = target.closest("[data-history-page]")
    if (historyPage && !historyPage.disabled) return this.choose({ "history-page": historyPage.dataset.historyPage })
    const tab = target.closest(".ob-tab")
    if (tab && widget) return this.choose({ [`${widget}-${this.tablist(tab)}`]: tab.textContent, ...(widget === "history" ? { "history-page": null } : {}) })
    const dot = target.closest(".ob-link-dot")
    if (dot && widget && !["browse", "relative", "account", "markov", "history"].includes(widget)) return this.relink(widget, LINKS[(LINKS.indexOf(dot.dataset.link) + 1) % LINKS.length])
    if (target.closest(".ob-watchlist__add")) return this.choose({ browse: "open" })
    if (target.closest(".ob-pair-browser__done")) return this.choose({ browse: null, "browse-q": null })
    const toggle = target.closest(".ob-pair-row__watch")
    if (toggle) return this.watch(toggle.closest(".ob-pair-row").dataset.pair, toggle.getAttribute("aria-pressed") !== "true")
    const row = target.closest(".ob-watchlist-row")
    if (row && widget) return this.pick(widget, row.querySelector(".ob-watchlist-row__symbol").textContent)
    const item = target.closest(".ob-ticker-item")
    if (item) return this.choose({ "group-amber": item.dataset.symbol })
    if (this.param("menu")) return this.choose({})
  }

  // Esc closes an open menu, then restores an expanded widget.
  key(event) {
    if (event.key !== "Escape") return
    if (this.param("menu")) return this.choose({})
    if (this.param("expand")) return this.choose({ expand: null })
  }

  // Expand or a menu: opens it on `widget`, or closes it when it is already open there.
  toggle(name, widget) {
    this.choose({ [name]: this.param(name) === widget ? null : widget })
  }

  param(name) {
    return new URL(location.href).searchParams.get(name)
  }

  search(event) {
    if (!event.target.matches(".ob-search__input")) return
    clearTimeout(this.typing)
    const widget = event.target.closest("[data-widget]")?.dataset.widget
    if (!widget) return
    const value = event.target.value
    this.typing = setTimeout(() => this.choose({ [`${widget}-q`]: value, ...(widget === "history" ? { "history-page": null } : {}) }), 200)
  }

  async watch(pair, on) {
    const token = document.querySelector("meta[name=csrf-token]")?.content
    const url = on ? `/watches?pair=${encodeURIComponent(pair)}` : `/watches/${encodeURIComponent(pair)}`
    await fetch(url, { method: on ? "POST" : "DELETE", headers: { "X-CSRF-Token": token } })
    this.element.dispatchEvent(new CustomEvent("refresh:now"))
  }

  async checkUpdate() {
    const token = document.querySelector("meta[name=csrf-token]")?.content
    await fetch("/desktop_update", { method: "POST", headers: { "X-CSRF-Token": token } })
    this.element.dispatchEvent(new CustomEvent("refresh:now"))
  }

  async prioritize(event) {
    if (!event.target.closest(".ob-backfill")) return
    event.preventDefault()
    const feedback = this.element.querySelector("#backfill-feedback")
    const data = new FormData(event.target, event.submitter)
    data.set("run_id", this.element.querySelector(".ob-backfill-bar").dataset.runId)
    try {
      const response = await fetch("/backfill/priorities", {
        method: "POST",
        headers: { "X-CSRF-Token": document.querySelector("meta[name=csrf-token]")?.content },
        body: data
      })
      if (!response.ok) throw new Error("Priority could not be changed. The market may have started reading.")
      this.element.dispatchEvent(new CustomEvent("refresh:now"))
    } catch (error) {
      if (feedback) feedback.textContent = error.message
    }
  }

  tablist(tab) {
    return tab.closest("[role=tablist]").getAttribute("aria-label").toLowerCase()
  }

  relink(widget, next) {
    const symbol = this.element.querySelector(`[data-widget="${widget}"]`).dataset.symbol
    this.choose({ [`${widget}-link`]: next, [`${widget}-symbol`]: next === "none" ? symbol : null })
  }

  pick(widget, symbol) {
    const link = this.element.querySelector(`[data-widget="${widget}"] .ob-link-dot`).dataset.link
    this.choose({ [link === "none" ? `${widget}-symbol` : `group-${link}`]: symbol })
  }

  // Sets `changes` in the address and redraws. A menu closes on any choice but its own toggle.
  choose(changes) {
    const url = new URL(location.href)
    if (!("menu" in changes)) url.searchParams.delete("menu")
    for (const [key, value] of Object.entries(changes)) {
      if (value === null || value === undefined || value === "") url.searchParams.delete(key)
      else url.searchParams.set(key, value)
    }
    history.replaceState(history.state, "", url)
    this.element.dispatchEvent(new CustomEvent("refresh:now"))
  }
}
