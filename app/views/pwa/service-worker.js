// Obelisk's service worker (docs/pwa.md). The Desk is live, so it keeps only the shell: the
// fingerprinted assets, the icons and the offline page. The Desk itself, /graphql, the watches and
// anything else that carries market data always goes to the server and is never stored.

const SHELL = "obelisk-shell-v1"
const PRECACHE = [ "/offline.html", "/icon.svg", "/icon.png", "/icon-192.png" ]

self.addEventListener("install", (event) => {
  event.waitUntil(caches.open(SHELL).then((cache) => cache.addAll(PRECACHE)).then(() => self.skipWaiting()))
})

self.addEventListener("activate", (event) => {
  event.waitUntil(
    caches.keys()
      .then((keys) => Promise.all(keys.filter((key) => key !== SHELL).map((key) => caches.delete(key))))
      .then(() => self.clients.claim())
  )
})

self.addEventListener("fetch", (event) => {
  const request = event.request
  const url = new URL(request.url)
  if (request.method !== "GET" || url.origin !== self.location.origin) return

  if (request.mode === "navigate") {
    // Always the server's Desk; the offline page only when the server cannot be reached.
    event.respondWith(fetch(request).catch(() => caches.match("/offline.html")))
  } else if (url.pathname.startsWith("/assets/")) {
    // Propshaft fingerprints every asset, so a stored copy never goes stale.
    event.respondWith(caches.match(request).then((hit) => hit || fetchAndKeep(request)))
  } else if (PRECACHE.includes(url.pathname)) {
    event.respondWith(caches.match(request).then((hit) => hit || fetch(request)))
  }
  // Everything else (the Desk's refreshes, /graphql, /up) is left to the network.
})

async function fetchAndKeep(request) {
  const response = await fetch(request)
  if (response.ok) {
    const copy = response.clone()
    caches.open(SHELL).then((cache) => cache.put(request, copy))
  }
  return response
}
