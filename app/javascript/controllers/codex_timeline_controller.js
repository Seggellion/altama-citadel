import { Controller } from "@hotwired/stimulus"

// Encarta-style horizontally scrolling Codex timeline.
// Items carry their position as a CSS custom property --y (fractional years from the canvas
// start); CSS turns that into pixels with --ppy (pixels per year). This controller handles
// zoom, row packing, scrolling/panning, the centre-year readout, the popup and Find an Event.
const ZOOM_PRESETS = [6, 12, 24, 60, 120]          // pixels per year
const MARK_STEP = { 6: 100, 12: 50, 24: 25, 60: 10, 120: 5 }
const DEFAULT_PPY = 24
const ROW_GAP = 8                                  // minimum px between items in one row
const LABEL_SPACING = 520                          // px between repeated era names
const STORE = "codexTimeline."

export default class extends Controller {
  static targets = ["scroller", "canvas", "entries", "entry", "era", "org", "orgEvent", "readout",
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

  wheel(event) {
    if (event.ctrlKey) {
      event.preventDefault()
      this.stepZoom(event.deltaY < 0 ? 1 : -1)
    } else if (Math.abs(event.deltaY) > Math.abs(event.deltaX)) {
      event.preventDefault()
      this.hidePopup()
      this.scrollerTarget.scrollLeft += event.deltaY
    }
  }

  scrollerKey(event) {
    if (event.target !== this.scrollerTarget) return
    const page = this.scrollerTarget.clientWidth * 0.8
    const moves = { ArrowLeft: -60, ArrowRight: 60, PageUp: -page, PageDown: page }
    if (event.key in moves) {
      event.preventDefault()
      this.scrollerTarget.scrollBy({ left: moves[event.key], behavior: "smooth" })
    } else if (event.key === "Home") {
      event.preventDefault()
      this.jumpStart()
    } else if (event.key === "End") {
      event.preventDefault()
      this.centreOn(this.presentValue)
    }
  }

  // Drag the empty canvas to pan.
  panStart(event) {
    if (event.button !== 0 || event.target.closest(".enc-entry, .enc-era, button, a, input")) return
    const s = this.scrollerTarget
    // Leave the native scrollbar alone.
    const box = s.getBoundingClientRect()
    if (event.clientY > box.top + s.clientHeight || event.clientX > box.left + s.clientWidth) return
    this.pan = { x: event.clientX, left: s.scrollLeft, id: event.pointerId }
    this.onPanMove = (e) => { s.scrollLeft = this.pan.left - (e.clientX - this.pan.x) }
    this.onPanEnd = () => this.endPan()
    s.setPointerCapture(event.pointerId)
    s.addEventListener("pointermove", this.onPanMove)
    s.addEventListener("pointerup", this.onPanEnd)
    s.addEventListener("pointercancel", this.onPanEnd)
    s.classList.add("is-panning")
    this.hidePopup()
  }

  endPan() {
    if (!this.pan) return
    const s = this.scrollerTarget
    s.removeEventListener("pointermove", this.onPanMove)
    s.removeEventListener("pointerup", this.onPanEnd)
    s.removeEventListener("pointercancel", this.onPanEnd)
    if (s.hasPointerCapture?.(this.pan.id)) s.releasePointerCapture(this.pan.id)
    s.classList.remove("is-panning")
    this.pan = null
  }

  // ---- org events ---------------------------------------------------------------------------

  openOrgEvent(event) {
    event.stopPropagation()
    this.showOrgEvent(event.currentTarget.dataset.eventId)
  }

  orgEventKey(event) {
    if (event.key === "Enter" || event.key === " ") {
      event.preventDefault()
      this.showOrgEvent(event.currentTarget.dataset.eventId)
    }
  }

  // Opens the event's details popup (attendees, join/leave/edit) and closes any other.
  showOrgEvent(id) {
    this.hidePopup()
    this.element.querySelectorAll(".enc-org-popups .event-details").forEach((popup) => {
      popup.hidden = popup.dataset.id !== String(id)
    })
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
    else {
      this.hidePopup()
      this.element.querySelectorAll(".enc-org-popups .event-details").forEach((popup) => { popup.hidden = true })
    }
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
      if (el.dataset.eventId) this.showOrgEvent(el.dataset.eventId)
      else this.showPopupFor(el)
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
