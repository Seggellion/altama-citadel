import { Controller } from "@hotwired/stimulus"
import { formatLocal } from "local_time"

// Encarta-style horizontally scrolling Codex timeline.
// Items carry their position as a CSS custom property --y (fractional years from the canvas
// start); CSS turns that into pixels with --ppy (pixels per year). This controller handles
// zoom, row packing, scrolling/panning, the centre-year readout, the popup and Find an Event.
const ZOOM_PRESETS = [6, 12, 24, 60, 120]          // pixels per year
const MARK_STEP = { 6: 100, 12: 50, 24: 25, 60: 10, 120: 5 }
const DEFAULT_PPY = 24
const ROW_GAP = 8                                  // minimum px between items in one row
const DRAG_THRESHOLD = 4                           // px of movement before a press becomes a pan
const LABEL_SPACING = 520                          // px between repeated era names
const STORE = "codexTimeline."

export default class extends Controller {
  static targets = ["scroller", "canvas", "entries", "entry", "era", "org", "orgEvent", "readout", "panel",
                    "popup", "findDialog", "findInput", "findResults"]
  static values = { start: Number, end: Number, present: Number, prefix: String }

  connect() {
    this.onDocumentKey = this.documentKey.bind(this)
    this.onDocumentClick = this.documentClick.bind(this)
    document.addEventListener("keydown", this.onDocumentKey)
    document.addEventListener("click", this.onDocumentClick)

    const ppy = ZOOM_PRESETS.includes(Number(this.load("ppy"))) ? Number(this.load("ppy")) : DEFAULT_PPY
    const saved = parseFloat(this.load("centre"))
    const centre = Number.isFinite(saved) && saved >= this.startValue && saved <= this.endValue ? saved : this.presentValue
    this.applyZoom(ppy, centre)

    this.resizeObserver = new ResizeObserver(() => this.layout())
    this.resizeObserver.observe(this.scrollerTarget)

    if (this.hasPanelTarget) {
      this.onPanelClosed = () => this.panelClosed()
      this.panelTarget.addEventListener("codex-event-panel:closed", this.onPanelClosed)
    }
    this.focusSavedEvent()
  }

  disconnect() {
    document.removeEventListener("keydown", this.onDocumentKey)
    document.removeEventListener("click", this.onDocumentClick)
    this.resizeObserver?.disconnect()
    this.endPan()
  }

  // ---- zoom and layout ---------------------------------------------------------------------

  applyZoom(ppy, centreYear = this.centreYear()) {
    this.ppy = ppy
    this.canvasTarget.style.setProperty("--ppy", `${ppy}px`)
    this.canvasTarget.dataset.step = MARK_STEP[ppy]
    this.layout()
    this.centreOn(centreYear, "auto")
    this.save("ppy", ppy)
  }

  zoomIn()  { this.stepZoom(1) }
  zoomOut() { this.stepZoom(-1) }

  stepZoom(direction) {
    const index = ZOOM_PRESETS.indexOf(this.ppy) + direction
    if (index < 0 || index >= ZOOM_PRESETS.length) return
    this.hidePopup()
    this.applyZoom(ZOOM_PRESETS[index])
  }

  layout() {
    // Org events always show, in their own rows above the lore entries.
    this.canvasTarget.style.setProperty("--org-rows", this.pack(this.orgEventTargets))
    this.canvasTarget.style.setProperty("--entry-rows", this.pack(this.entryTargets))
    this.labelEras()
  }

  // Greedy row packing: earliest (then most important) first, each item into the first row
  // whose right edge leaves room for it. Sets --row on each item; returns the row count.
  pack(items) {
    const placed = items.map((el) => {
      const y = parseFloat(el.style.getPropertyValue("--y")) || 0
      const width = el.offsetWidth
      const left = el.dataset.anchor === "start" ? y * this.ppy : y * this.ppy - width / 2
      return { el, y, left, width, importance: Number(el.dataset.importance) || 0 }
    })
    placed.sort((a, b) => a.y - b.y || b.importance - a.importance)

    const rowEnds = []
    for (const item of placed) {
      let row = rowEnds.findIndex((end) => end + ROW_GAP <= item.left)
      if (row === -1) row = rowEnds.push(0) - 1
      rowEnds[row] = item.left + item.width
      item.el.style.setProperty("--row", row)
    }
    return rowEnds.length
  }

  // Repeat each era's name along its stripe, Encarta-style.
  labelEras() {
    for (const era of this.eraTargets) {
      const width = (parseFloat(era.style.getPropertyValue("--len")) || 0) * this.ppy
      const count = Math.max(1, Math.floor(width / LABEL_SPACING))
      era.replaceChildren(...Array.from({ length: count }, (_, i) => {
        const label = document.createElement("span")
        label.className = "enc-era__label"
        label.style.left = `${i * LABEL_SPACING + 10}px`
        label.textContent = era.dataset.name
        return label
      }))
    }
  }

  // ---- scrolling ---------------------------------------------------------------------------

  centreYear() {
    const s = this.scrollerTarget
    return this.startValue + (s.scrollLeft + s.clientWidth / 2) / this.ppy
  }

  centreOn(year, behavior = "smooth") {
    const s = this.scrollerTarget
    s.scrollTo({ left: (year - this.startValue) * this.ppy - s.clientWidth / 2, behavior })
    this.updateReadout()
  }

  jumpStart() {
    this.hidePopup()
    this.scrollerTarget.scrollTo({ left: 0, behavior: "smooth" })
  }

  scrolled() {
    if (this.ticking) return
    this.ticking = true
    requestAnimationFrame(() => {
      this.ticking = false
      this.updateReadout()
    })
  }

  updateReadout() {
    const year = this.centreYear()
    if (this.hasReadoutTarget) this.readoutTarget.textContent = this.yearLabel(Math.round(year))
    this.save("centre", year.toFixed(2))
  }

  // Mouse wheel: Ctrl zooms; Shift scrolls sideways; a plain wheel scrolls up/down while the
  // timeline can scroll that way, and only turns into sideways scrolling when it can't (no rows
  // below, or already at that edge). Trackpad sideways swipes are left to the browser, and events
  // we don't use are never cancelled, so the page around the timeline can still scroll.
  wheel(event) {
    const s = this.scrollerTarget
    if (event.ctrlKey) {
      event.preventDefault()
      this.stepZoom(event.deltaY < 0 ? 1 : -1)
      return
    }
    if (Math.abs(event.deltaX) > Math.abs(event.deltaY)) return // horizontal swipe: native

    const delta = this.wheelPixels(event, event.deltaY)
    if (delta === 0) return
    if (event.shiftKey) {
      event.preventDefault() // some browsers map Shift+wheel themselves; do it consistently
      this.hidePopup()
      s.scrollLeft += delta
      return
    }
    const maxTop = s.scrollHeight - s.clientHeight
    const canScrollVertically = delta < 0 ? s.scrollTop > 0 : s.scrollTop < maxTop - 1
    if (canScrollVertically) return // native vertical scroll

    const maxLeft = s.scrollWidth - s.clientWidth
    const canScrollSideways = delta < 0 ? s.scrollLeft > 0 : s.scrollLeft < maxLeft - 1
    if (!canScrollSideways) return // let the page scroll
    event.preventDefault()
    this.hidePopup()
    s.scrollLeft += delta
  }

  // Wheel deltas can be in pixels, lines or pages.
  wheelPixels(event, delta) {
    if (event.deltaMode === 1) return delta * 40
    if (event.deltaMode === 2) return delta * this.scrollerTarget.clientWidth * 0.8
    return delta
  }

  scrollerKey(event) {
    if (event.target !== this.scrollerTarget) return
    const page = this.scrollerTarget.clientWidth * 0.8
    const moves = {
      ArrowLeft: { left: -60 }, ArrowRight: { left: 60 },
      ArrowUp: { top: -60 }, ArrowDown: { top: 60 },
      PageUp: { left: -page }, PageDown: { left: page }
    }
    if (event.key in moves) {
      event.preventDefault()
      this.scrollerTarget.scrollBy({ ...moves[event.key], behavior: "smooth" })
    } else if (event.key === "Home") {
      event.preventDefault()
      this.jumpStart()
    } else if (event.key === "End") {
      event.preventDefault()
      this.centreOn(this.presentValue)
    }
  }

  // Click and drag pans the timeline in both directions, from anywhere except an entry, an org
  // event or a control. A press only becomes a drag after DRAG_THRESHOLD px of movement, so a
  // plain click (e.g. on an era band) still works; the click that ends a real drag is swallowed.
  panStart(event) {
    if (event.pointerType === "touch") return // touch scrolls natively
    if (event.button !== 0 || event.target.closest(".enc-entry, button, a, input, select, textarea, label")) return
    const s = this.scrollerTarget
    // Leave the native scrollbars alone.
    const box = s.getBoundingClientRect()
    if (event.clientY > box.top + s.clientHeight || event.clientX > box.left + s.clientWidth) return

    event.preventDefault() // no text selection or native drag-and-drop while panning
    s.focus({ preventScroll: true })
    this.pan = { x: event.clientX, y: event.clientY, left: s.scrollLeft, top: s.scrollTop, id: event.pointerId, moved: false }
    this.onPanMove = (e) => this.panMove(e)
    this.onPanEnd = () => this.endPan()
    s.addEventListener("pointermove", this.onPanMove)
    s.addEventListener("pointerup", this.onPanEnd)
    s.addEventListener("pointercancel", this.onPanEnd)
    s.addEventListener("lostpointercapture", this.onPanEnd)
  }

  panMove(event) {
    const pan = this.pan
    if (!pan) return
    const dx = event.clientX - pan.x
    const dy = event.clientY - pan.y
    if (!pan.moved) {
      if (Math.hypot(dx, dy) < DRAG_THRESHOLD) return
      pan.moved = true
      // Capture only once it is a real drag: capturing on press would retarget a plain click
      // (e.g. on an era band) to the scroller.
      this.scrollerTarget.setPointerCapture(pan.id)
      this.scrollerTarget.classList.add("is-panning")
      this.hidePopup()
    }
    this.scrollerTarget.scrollLeft = pan.left - dx
    this.scrollerTarget.scrollTop = pan.top - dy
  }

  endPan() {
    const pan = this.pan
    if (!pan) return
    this.pan = null
    const s = this.scrollerTarget
    s.removeEventListener("pointermove", this.onPanMove)
    s.removeEventListener("pointerup", this.onPanEnd)
    s.removeEventListener("pointercancel", this.onPanEnd)
    s.removeEventListener("lostpointercapture", this.onPanEnd)
    if (s.hasPointerCapture?.(pan.id)) s.releasePointerCapture(pan.id)
    s.classList.remove("is-panning")
    if (pan.moved) {
      // Swallow the click the browser fires after the drag, so it can't open a popup.
      const swallow = (e) => { e.stopPropagation(); e.preventDefault() }
      window.addEventListener("click", swallow, { capture: true, once: true })
      setTimeout(() => window.removeEventListener("click", swallow, { capture: true }), 0)
    }
  }

  // ---- pull-out panel (event details, New event wizard, edit tabs) ------------------------

  // From an element carrying data-panel-url: an org event (double-click) or the New event button.
  openPanelFrom(event) {
    event.preventDefault()
    event.stopPropagation()
    const el = event.currentTarget
    this.openPanel(el.dataset.panelUrl, el)
  }

  // "More ▸" in the caption card.
  moreFromPopup(event) {
    event.stopPropagation()
    const el = this.popupFor
    if (el?.dataset.panelUrl) this.openPanel(el.dataset.panelUrl, el)
  }

  openPanel(url, sourceEl) {
    if (!url || !this.hasPanelTarget) return
    const panel = this.application.getControllerForElementAndIdentifier(this.panelTarget, "codex-event-panel")
    if (!panel) return
    this.hidePopup()
    this.element.querySelectorAll(".enc-entry.is-selected").forEach((el) => el.classList.remove("is-selected"))
    if (sourceEl?.classList.contains("enc-entry")) sourceEl.classList.add("is-selected")
    panel.open(url, sourceEl)
  }

  // The panel dispatches codex-event-panel:closed; drop the selection outline.
  panelClosed() {
    this.element.querySelectorAll(".enc-entry.is-selected").forEach((el) => el.classList.remove("is-selected"))
  }

  // After a save the panel reloads the page and leaves the event id here: centre on it and flash it.
  focusSavedEvent() {
    const id = this.load("focusEvent")
    if (id === null) return
    try { sessionStorage.removeItem(STORE + "focusEvent") } catch { /* ignore */ }
    const el = this.orgEventTargets.find((item) => item.dataset.eventId === id)
    if (el) this.focusEntry(el)
  }

  // ---- popup -------------------------------------------------------------------------------

  openPopup(event) {
    event.stopPropagation()
    this.showPopupFor(event.currentTarget)
  }

  itemKey(event) {
    if (event.key === "Enter" || event.key === " ") {
      event.preventDefault()
      this.showPopupFor(event.currentTarget)
    }
  }

  showPopupFor(el) {
    const popup = this.popupTarget
    const data = el.dataset
    popup.querySelector('[data-field="date"]').textContent = data.date || ""
    popup.querySelector('[data-field="title"]').textContent = data.title || ""
    const era = popup.querySelector('[data-field="era"]')
    era.textContent = data.era || ""
    era.hidden = !data.era
    const caption = popup.querySelector('[data-field="caption"]')
    caption.textContent = data.caption && data.caption !== data.title ? data.caption : ""
    caption.hidden = !caption.textContent
    const link = popup.querySelector('[data-field="article"]')
    link.hidden = !data.articleUrl
    if (data.articleUrl) link.href = data.articleUrl
    else link.removeAttribute("href")
    // Org events: real-world date, attendance and "More ▸" (opens the pull-out panel). With a
    // start instant, both dates are shown in the browser's own time zone.
    const real = popup.querySelector('[data-field="real"]')
    const start = data.start ? new Date(data.start) : null
    if (start && !isNaN(start)) {
      popup.querySelector('[data-field="date"]').textContent = formatLocal(start, "sc-datetime", Number(data.scOffset) || 0)
      real.textContent = `${formatLocal(start, "datetime")} · ${start.toISOString().slice(11, 16)} UTC`
    } else {
      real.textContent = data.realDate || ""
    }
    real.hidden = !real.textContent
    const attendance = popup.querySelector('[data-field="attendance"]')
    attendance.textContent = data.attendance || ""
    attendance.hidden = !data.attendance
    if (data.attendance) caption.hidden = true // the attendee names live in the panel
    popup.querySelector('[data-field="more"]').hidden = !data.panelUrl

    popup.hidden = false
    // Fixed (viewport) coordinates, so the horizontal scroller cannot clip the popup.
    const rect = el.getBoundingClientRect()
    const width = popup.offsetWidth
    const height = popup.offsetHeight
    const left = Math.min(Math.max(8, rect.left + rect.width / 2 - width / 2), window.innerWidth - width - 8)
    let top = rect.bottom + 6
    if (top + height > window.innerHeight - 8) top = Math.max(8, rect.top - height - 6)
    popup.style.left = `${left}px`
    popup.style.top = `${top}px`
    this.popupFor = el
  }

  hidePopup() {
    if (this.hasPopupTarget) this.popupTarget.hidden = true
    this.popupFor = null
  }

  documentClick(event) {
    if (this.hasPopupTarget && !this.popupTarget.hidden && !this.popupTarget.contains(event.target)) this.hidePopup()
  }

  documentKey(event) {
    if (event.key !== "Escape") return
    if (this.hasFindDialogTarget && !this.findDialogTarget.hidden) this.closeFind()
    else this.hidePopup()
  }

  // ---- Find an Event -----------------------------------------------------------------------

  openFind(event) {
    event?.stopPropagation()
    this.hidePopup()
    // Org events are searchable too (their caption data holds the attendee names).
    this.findIndex ||= [...this.orgEventTargets, ...this.entryTargets].map((el) => ({
      el,
      year: Number(el.dataset.year),
      title: el.dataset.title || "",
      text: [el.dataset.title, el.dataset.caption, el.dataset.era].join(" ").toLowerCase()
    })).sort((a, b) => a.year - b.year)
    this.findDialogTarget.hidden = false
    this.findInputTarget.value = ""
    this.filterFind()
    this.findInputTarget.focus()
  }

  closeFind() {
    this.findDialogTarget.hidden = true
    this.scrollerTarget.focus({ preventScroll: true })
  }

  filterFind() {
    const query = this.findInputTarget.value.trim().toLowerCase()
    let results
    if (/^-?\d{1,4}$/.test(query)) {
      const year = Number(query)
      results = [{ jump: year, label: `Go to ${this.yearLabel(year)}` },
                 ...this.findIndex.filter((item) => item.year === year)]
    } else {
      const words = query.split(/\s+/).filter(Boolean)
      results = this.findIndex.filter((item) => words.every((w) => item.text.includes(w)))
    }
    this.findResults = results.slice(0, 100)
    this.findSelected = 0
    this.renderFindResults()
  }

  renderFindResults() {
    const list = this.findResultsTarget
    list.replaceChildren(...this.findResults.map((result, index) => {
      const li = document.createElement("li")
      li.setAttribute("role", "option")
      li.className = "enc-find__result"
      li.setAttribute("aria-selected", index === this.findSelected)
      if (result.jump !== undefined) {
        li.textContent = result.label
      } else {
        const year = document.createElement("span")
        year.className = "enc-find__year"
        year.textContent = result.year
        li.append(year, document.createTextNode(result.title))
      }
      li.addEventListener("click", () => { this.findSelected = index; this.renderFindResults() })
      li.addEventListener("dblclick", () => { this.findSelected = index; this.chooseFind() })
      return li
    }))
    if (!this.findResults.length) {
      const li = document.createElement("li")
      li.className = "enc-find__empty"
      li.textContent = "No matching events."
      list.append(li)
    }
    list.children[this.findSelected]?.scrollIntoView({ block: "nearest" })
  }

  findKey(event) {
    const moves = { ArrowDown: 1, ArrowUp: -1 }
    if (event.key in moves) {
      event.preventDefault()
      const max = this.findResults.length - 1
      this.findSelected = Math.min(max, Math.max(0, this.findSelected + moves[event.key]))
      this.renderFindResults()
    } else if (event.key === "Enter") {
      event.preventDefault()
      this.chooseFind()
    }
  }

  chooseFind() {
    const result = this.findResults?.[this.findSelected]
    if (!result) return
    this.closeFind()
    if (result.jump !== undefined) this.centreOn(result.jump)
    else this.focusEntry(result.el)
  }

  focusEntry(el) {
    this.centreOn(this.startValue + (parseFloat(el.style.getPropertyValue("--y")) || 0))
    const reveal = () => {
      el.classList.remove("is-flash")
      void el.offsetWidth // restart the flash animation
      el.classList.add("is-flash")
      setTimeout(() => el.classList.remove("is-flash"), 1600)
      this.showPopupFor(el)
      el.focus({ preventScroll: true })
    }
    // Wait for the smooth scroll to settle before placing the popup.
    let done = false
    const finish = () => { if (!done) { done = true; reveal() } }
    this.scrollerTarget.addEventListener("scrollend", finish, { once: true })
    setTimeout(finish, 700)
  }

  // ---- helpers -----------------------------------------------------------------------------

  yearLabel(year) {
    return this.prefixValue ? `${this.prefixValue} ${year}` : String(year)
  }

  load(key) {
    try { return sessionStorage.getItem(STORE + key) } catch { return null }
  }

  save(key, value) {
    try { sessionStorage.setItem(STORE + key, value) } catch { /* storage unavailable */ }
  }
}
