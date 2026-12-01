import { Controller } from "@hotwired/stimulus"
import { Turbo } from "@hotwired/turbo-rails"

// opal's refresh_controller, trimmed to what the Desk needs: every `seconds`, and when asked
// (refresh:now), while the tab is in view, it fetches the page again and morphs this frame's children
// into what came back, so widgets take the new readings in place. A request that comes while one is
// drawing is one more draw after it. The ETag the page answers with is sent back, so a Desk whose
// feeds saved nothing new costs a 304.
export default class extends Controller {
  static values = { seconds: { type: Number, default: 1 } }

  connect() {
    this.etag = null
    this.timer = setInterval(() => this.reload(), this.secondsValue * 1000)
    this.now = () => this.reload()
    this.element.addEventListener("refresh:now", this.now)
    this.shown = () => { if (!document.hidden) this.reload() }
    document.addEventListener("visibilitychange", this.shown)
  }

  disconnect() {
    clearInterval(this.timer)
    this.element.removeEventListener("refresh:now", this.now)
    document.removeEventListener("visibilitychange", this.shown)
  }

  async reload() {
    if (document.hidden) return
    if (this.busy) return (this.again = true)
    this.busy = true
    this.again = false
    try {
      const url = location.href
      const headers = { Accept: "text/html" }
      if (this.etag && this.etagUrl === url) headers["If-None-Match"] = this.etag
      const response = await fetch(url, { cache: "no-store", headers })
      if (response.status === 304 || !response.ok) return
      this.etag = response.headers.get("ETag")
      this.etagUrl = url
      const page = new DOMParser().parseFromString(await response.text(), "text/html")
      const frame = page.getElementById(this.element.id)
      if (frame && url === location.href && this.element.isConnected) Turbo.morphChildren(this.element, frame)
    } catch {
      // The next tick tries again.
    } finally {
      this.busy = false
      if (this.again) this.reload()
    }
  }
}
