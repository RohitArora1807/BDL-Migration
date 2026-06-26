// If you want to use Phoenix channels, run `mix help phx.gen.channel`
// to get started and then uncomment the line below.
// import "./user_socket.js"

// You can include dependencies in two ways.
//
// The simplest option is to put them in assets/vendor and
// import them using relative paths:
//
//     import "../vendor/some-package.js"
//
// Alternatively, you can `npm install some-package --prefix assets` and import
// them using a path starting with the package name:
//
//     import "some-package"
//
// If you have dependencies that try to import CSS, esbuild will generate a separate `app.css` file.
// To load it, simply add a second `<link>` to your `root.html.heex` file.

// Include phoenix_html to handle method=PUT/DELETE in forms and buttons.
import "phoenix_html"
// Establish Phoenix Socket and LiveView configuration.
import {Socket} from "phoenix"
import {LiveSocket} from "phoenix_live_view"
import {hooks as colocatedHooks} from "phoenix-colocated/bdl"
import topbar from "../vendor/topbar"
import {StripeIdentity, StripeCard} from "./stripe_hooks"

const Hooks = {}
Hooks.StripeIdentity = StripeIdentity
Hooks.StripeCard = StripeCard

function _geoDistanceKm([lng1, lat1], [lng2, lat2]) {
  const R = 6371
  const dLat = ((lat2 - lat1) * Math.PI) / 180
  const dLng = ((lng2 - lng1) * Math.PI) / 180
  const a = Math.sin(dLat / 2) ** 2 +
    Math.cos((lat1 * Math.PI) / 180) * Math.cos((lat2 * Math.PI) / 180) * Math.sin(dLng / 2) ** 2
  return R * 2 * Math.atan2(Math.sqrt(a), Math.sqrt(1 - a))
}

// Both maps (small + neighborhood) geocode the same address. Cache the
// in-flight Promise so the second mount reuses the first fetch result.
const _geocodeCache = {}
function _geocodeLocation(location, token) {
  if (_geocodeCache[location]) return _geocodeCache[location]
  const url = `https://api.mapbox.com/geocoding/v5/mapbox.places/${encodeURIComponent(location)}.json?access_token=${token}&limit=1`
  _geocodeCache[location] = fetch(url)
    .then(r => r.json())
    .then(data => {
      if (!data.features || !data.features.length) throw new Error('no results')
      return data.features[0].center
    })
    .catch(err => { delete _geocodeCache[location]; throw err })
  return _geocodeCache[location]
}

// Mapbox hardcodes IDs like "shadowGradient" inside its SVG. Two maps on the
// same page produce duplicate IDs and LiveView warns on every tick.
// We use a MutationObserver to rename each new ID the instant Mapbox creates
// it, prefixing it with the container's own id so both maps stay isolated.
function _watchAndPatchMapIds(container) {
  const prefix = container.id + '-'

  function patch() {
    container.querySelectorAll('[id]').forEach(el => {
      if (el.id.startsWith(prefix)) return  // already patched
      const oldId = el.id
      const newId = prefix + oldId
      el.id = newId
      // Also fix any url(#oldId) references inside this container
      container.querySelectorAll('[fill],[filter],[clip-path]').forEach(ref => {
        for (const attr of ['fill', 'filter', 'clip-path']) {
          const val = ref.getAttribute(attr)
          if (val && val.includes(`#${oldId}`)) {
            ref.setAttribute(attr, val.replaceAll(`#${oldId}`, `#${newId}`))
          }
        }
      })
    })
  }

  const observer = new MutationObserver(patch)
  observer.observe(container, { childList: true, subtree: true })
  patch()  // also run once immediately for anything already in the DOM
  return observer
}

// Load Mapbox GL JS + CSS on demand (first hook to mount triggers the fetch;
// subsequent hooks reuse the same resolved Promise — zero extra requests).
// This removes mapbox-gl.js from the render-blocking critical path entirely.
const _MAPBOX_VER = 'v3.4.0'
let _mapboxReady = null
function _loadMapbox() {
  if (_mapboxReady) return _mapboxReady
  if (typeof mapboxgl !== 'undefined') { _mapboxReady = Promise.resolve(); return _mapboxReady }
  _mapboxReady = new Promise((resolve, reject) => {
    if (!document.querySelector('link[href*="mapbox-gl.css"]')) {
      const link = document.createElement('link')
      link.rel = 'stylesheet'
      link.href = `https://api.mapbox.com/mapbox-gl-js/${_MAPBOX_VER}/mapbox-gl.css`
      document.head.appendChild(link)
    }
    const script = document.createElement('script')
    script.src = `https://api.mapbox.com/mapbox-gl-js/${_MAPBOX_VER}/mapbox-gl.js`
    script.onload = resolve
    script.onerror = () => { _mapboxReady = null; reject() }
    document.head.appendChild(script)
  })
  return _mapboxReady
}

Hooks.MapboxMap = {
  mounted() {
    const token = this.el.dataset.token
    if (!token) return

    // Register LiveView event handler immediately — events can arrive before the
    // map is visible, so we guard with `if (!this._map) return` inside.
    this.handleEvent('update_neighborhood_markers', ({ amenities, category }) => {
      if (!this._map) return
      this._amenityMarkers.forEach(m => m.remove())
      this._amenityMarkers = []
      if (!amenities || !amenities.length || category === 'none') return
      const filtered = amenities.filter(a => a.category === category).slice(0, 10)
      this._amenityMarkers = filtered.map(a =>
        new mapboxgl.Marker({ color: '#2563eb' })
          .setLngLat(a.coordinates)
          .setPopup(new mapboxgl.Popup({ offset: 25 }).setText(`${a.name} · ${a.distance} mi`))
          .addTo(this._map)
      )
    })

    // Defer Mapbox init until the container is 200px from entering the viewport.
    // This keeps Mapbox JS off the critical path and out of initial TBT.
    const io = new IntersectionObserver(entries => {
      if (!entries[0].isIntersecting) return
      io.disconnect()
      this._io = null
      this._initMap(token)
    }, { rootMargin: '200px 0px' })
    io.observe(this.el)
    this._io = io
  },

  _initMap(token) {
    const location = this.el.dataset.location
    const isNeighborhood = this.el.id === 'property-map-neighborhood'

    _loadMapbox().then(() => {
      mapboxgl.accessToken = token
      const map = new mapboxgl.Map({
        container: this.el,
        style: 'mapbox://styles/mapbox/streets-v12',
        center: [-80.0, 39.6],
        zoom: 12,
      })
      map.addControl(new mapboxgl.NavigationControl(), 'top-right')
      this._map = map
      this._amenityMarkers = []
      this._idObserver = _watchAndPatchMapIds(this.el)

      if (location) {
        _geocodeLocation(location, token)
          .then(async ([lng, lat]) => {
            new mapboxgl.Marker({ color: '#ef4444' })
              .setLngLat([lng, lat])
              .setPopup(new mapboxgl.Popup({ offset: 25 }).setText(location))
              .addTo(map)
            map.flyTo({ center: [lng, lat], zoom: 14, duration: 1000 })

            if (!isNeighborhood) return

            const CATEGORIES = ['school', 'hospital', 'park', 'grocery', 'restaurant', 'bank', 'entertainment', 'sports_facility']
            const results = await Promise.all(
              CATEGORIES.map(cat =>
                fetch(`https://api.mapbox.com/search/searchbox/v1/category/${cat}?proximity=${lng},${lat}&limit=5&access_token=${token}`)
                  .then(r => r.ok ? r.json() : { features: [] })
                  .then(d => (d.features || [])
                    .filter(f => f.geometry?.coordinates)
                    .map(f => {
                      const distKm = _geoDistanceKm([lng, lat], f.geometry.coordinates)
                      const distMiles = Math.round((distKm / 1.60934) * 100) / 100
                      const category = cat === 'sports_facility' ? 'sports' : cat
                      return { name: f.properties.name, category, distance: distMiles, coordinates: f.geometry.coordinates }
                    })
                  )
                  .catch(() => [])
              )
            )

            const amenities = results.flat().sort((a, b) => a.distance - b.distance)
            this.pushEvent('neighborhood_loaded', { amenities })
          })
          .catch(() => {})
      }
    }).catch(() => {})
  },

  destroyed() {
    if (this._io) { this._io.disconnect(); this._io = null }
    if (this._idObserver) { this._idObserver.disconnect(); this._idObserver = null }
    if (this._map) { this._map.remove(); this._map = null }
  }
}

Hooks.PhoneInput = {
  mounted() {
    this.el.addEventListener("keydown", e => {
      const allowed = ["Backspace", "Delete", "Tab", "Enter", "ArrowLeft", "ArrowRight", "Home", "End"]
      if (allowed.includes(e.key)) return
      if (e.ctrlKey || e.metaKey) return
      if (!/[0-9+\-()\s.]/.test(e.key)) e.preventDefault()
    })
  }
}

Hooks.Typewriter = {
  mounted() {
    const words = JSON.parse(this.el.dataset.words || '[]')
    if (!words.length) return
    const TYPE_SPEED = 80, DELETE_SPEED = 50
    const PAUSE_AFTER_TYPE = 1800, PAUSE_AFTER_DELETE = 300
    let displayed = '', wordIndex = 0, isDeleting = false, tid = null

    const tick = () => {
      const current = words[wordIndex]
      if (!isDeleting && displayed === current) {
        tid = setTimeout(() => { isDeleting = true; tick() }, PAUSE_AFTER_TYPE)
        return
      }
      if (isDeleting && displayed === '') {
        tid = setTimeout(() => {
          isDeleting = false
          wordIndex = (wordIndex + 1) % words.length
          tick()
        }, PAUSE_AFTER_DELETE)
        return
      }
      displayed = isDeleting ? current.slice(0, displayed.length - 1) : current.slice(0, displayed.length + 1)
      this.el.textContent = displayed
      tid = setTimeout(tick, isDeleting ? DELETE_SPEED : TYPE_SPEED)
    }

    // Defer start until browser is idle so it doesn't compete with LCP
    const start = () => tick()
    if ('requestIdleCallback' in window) {
      requestIdleCallback(start, { timeout: 500 })
    } else {
      setTimeout(start, 100)
    }
  },
  destroyed() { if (this._tid) clearTimeout(this._tid) }
}

const csrfToken = document.querySelector("meta[name='csrf-token']").getAttribute("content")
const liveSocket = new LiveSocket("/live", Socket, {
  longPollFallbackMs: 10000,
  params: {_csrf_token: csrfToken},
  hooks: {...colocatedHooks, ...Hooks},
})

// POST-based session handoff from LiveView auth
window.addEventListener("phx:submit_session", ({detail}) => {
  const form = document.createElement("form")
  form.method = "post"
  form.action = "/auth/session"
  const t = document.createElement("input")
  t.type = "hidden"
  t.name = "t"
  t.value = detail.token
  const csrf = document.createElement("input")
  csrf.type = "hidden"
  csrf.name = "_csrf_token"
  csrf.value = document.querySelector("meta[name='csrf-token']").getAttribute("content")
  form.appendChild(t)
  form.appendChild(csrf)
  document.body.appendChild(form)
  form.submit()
})

// Show progress bar on live navigation and form submits
topbar.config({barColors: {0: "#29d"}, shadowColor: "rgba(0, 0, 0, .3)"})
window.addEventListener("phx:page-loading-start", _info => topbar.show(300))
window.addEventListener("phx:page-loading-stop", _info => topbar.hide())

// connect if there are any LiveViews on the page
liveSocket.connect()

// expose liveSocket on window for web console debug logs and latency simulation:
// >> liveSocket.enableDebug()
// >> liveSocket.enableLatencySim(1000)  // enabled for duration of browser session
// >> liveSocket.disableLatencySim()
window.liveSocket = liveSocket

// The lines below enable quality of life phoenix_live_reload
// development features:
//
//     1. stream server logs to the browser console
//     2. click on elements to jump to their definitions in your code editor
//
if (process.env.NODE_ENV === "development") {
  window.addEventListener("phx:live_reload:attached", ({detail: reloader}) => {
    // Enable server log streaming to client.
    // Disable with reloader.disableServerLogs()
    reloader.enableServerLogs()

    // Open configured PLUG_EDITOR at file:line of the clicked element's HEEx component
    //
    //   * click with "c" key pressed to open at caller location
    //   * click with "d" key pressed to open at function component definition location
    let keyDown
    window.addEventListener("keydown", e => keyDown = e.key)
    window.addEventListener("keyup", _e => keyDown = null)
    window.addEventListener("click", e => {
      if(keyDown === "c"){
        e.preventDefault()
        e.stopImmediatePropagation()
        reloader.openEditorAtCaller(e.target)
      } else if(keyDown === "d"){
        e.preventDefault()
        e.stopImmediatePropagation()
        reloader.openEditorAtDef(e.target)
      }
    }, true)

    window.liveReloader = reloader
  })
}

