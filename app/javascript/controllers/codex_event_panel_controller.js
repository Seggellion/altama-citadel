import { Controller } from "@hotwired/stimulus"

// The Codex timeline's pull-out panel (right edge). Content is loaded into a Turbo Frame from
// CodexEventsController: event details, the New event / series wizard, and the edit tabs.
// This controller slides the panel in and out, traps focus while it is open, runs the wizard
// steps and edit tabs, the series date rows and the live SC date previews, and reloads the page
// after a save so the timeline shows the change.
const STORE_FOCUS = "codexTimeline.focusEvent"
const FOCUSABLE = "a[href], button:not([disabled]), input:not([disabled]):not([type=hidden]), select:not([disabled]), textarea:not([disabled]), [tabindex]:not([tabindex='-1'])"

export default class extends Controller {
  static targets = ["frame", "title", "form", "step", "railStep", "back", "next", "finish",
                    "tab", "tabPane", "rows", "rowTemplate", "rowCount", "addRow", "summary", "saved", "confirm"]
  static values = { offset: Number }

  connect() {
    this.onFrameLoad = () => this.frameLoaded()
    this.frameTarget.addEventListener("turbo:frame-load", this.onFrameLoad)
    this.onKeydown = (event) => this.keydown(event)
    this.element.addEventListener("keydown", this.onKeydown)
  }

  disconnect() {
    this.frameTarget.removeEventListener("turbo:frame-load", this.onFrameLoad)
    this.element.removeEventListener("keydown", this.onKeydown)
  }

  // ---- open / close -------------------------------------------------------------------------

  open(url, returnFocusTo = null) {
    this.returnFocusTo = returnFocusTo
    this.element.classList.add("is-open")
    this.element.removeAttribute("inert")
    this.element.setAttribute("aria-hidden", "false")
    if (this.frameTarget.getAttribute("src") === url) this.frameTarget.reload()
    else this.frameTarget.setAttribute("src", url)
  }

  close() {
    if (!this.isOpen()) return
    this.element.classList.remove("is-open")
    this.element.setAttribute("inert", "")
    this.element.setAttribute("aria-hidden", "true")
    this.frameTarget.removeAttribute("src")
    // Drop the old content so the next open doesn't flash it while loading.
    this.frameTarget.innerHTML = '<div class="enc-panel__content"><div class="enc-panel__body enc-panel__body--centred">Loading…</div></div>'
    this.dispatch("closed")
    const target = this.returnFocusTo
    this.returnFocusTo = null
    if (target?.isConnected) target.focus({ preventScroll: true })
  }

  isOpen() {
    return this.element.classList.contains("is-open")
  }

  keydown(event) {
    if (!this.isOpen()) return
    if (event.key === "Escape") {
      event.preventDefault()
      event.stopPropagation()
      if (this.hasConfirmTarget && !this.confirmTarget.hidden) this.cancelDelete()
      else this.close()
    } else if (event.key === "Tab") {
      this.trapFocus(event)
    }
  }

  // Keep Tab / Shift+Tab inside the panel while it is open.
  trapFocus(event) {
    const items = [...this.element.querySelectorAll(FOCUSABLE)].filter((el) => el.offsetParent !== null)
    if (!items.length) return
    const first = items[0]
    const last = items[items.length - 1]
    if (event.shiftKey && document.activeElement === first) {
      event.preventDefault()
      last.focus()
    } else if (!event.shiftKey && document.activeElement === last) {
      event.preventDefault()
      first.focus()
    }
  }

  // New content arrived in the frame: set up the wizard / tabs and move focus into the panel.
  frameLoaded() {
    if (!this.isOpen()) return
    if (this.hasFormTarget) {
      const mode = this.formTarget.dataset.mode
      if (mode === "wizard") {
        this.kindChanged()
        this.showStep(Number(this.formTarget.dataset.initialStep) || 1)
        this.updateRowCount()
      } else if (mode === "tabs") {
        this.showTab(this.formTarget.dataset.initialTab || "what")
      }
      this.formTarget.querySelectorAll("[data-sc-preview]").forEach((el) => this.updatePreview(el))
    }
    const focusTarget = this.element.querySelector(".has-error input, .has-error select, .has-error textarea") ||
      this.element.querySelector(".enc-panel__body " + FOCUSABLE + ", form " + FOCUSABLE) ||
      this.element.querySelector(".enc-panel__close")
    focusTarget?.focus({ preventScroll: true })
  }

  // A save or delete finished: remember the event and reload so the timeline shows it.
  savedTargetConnected(el) {
    try { sessionStorage.setItem(STORE_FOCUS, el.dataset.eventId || "") } catch { /* ignore */ }
    setTimeout(() => {
      if (window.Turbo?.visit) window.Turbo.visit(window.location.href, { action: "replace" })
      else window.location.reload()
    }, 500)
  }

  // ---- wizard (new event / series) ----------------------------------------------------------

  kindChanged() {
    const checked = this.element.querySelector("input[name='codex_event[kind]']:checked")
    const kind = checked ? checked.value : "event"
    this.element.querySelectorAll("[data-kind-only]").forEach((block) => {
      const active = block.dataset.kindOnly === kind
      block.hidden = !active
      block.querySelectorAll("input, select, textarea, button").forEach((field) => { field.disabled = !active })
    })
    if (this.hasTitleTarget && this.titleTarget.dataset.titleEvent) {
      this.titleTarget.textContent = kind === "series" ? this.titleTarget.dataset.titleSeries : this.titleTarget.dataset.titleEvent
    }
    this.updateRowCount()
  }

  showStep(step) {
    this.currentStep = step
    this.stepTargets.forEach((pane) => { pane.hidden = Number(pane.dataset.step) !== step })
    this.railStepTargets.forEach((item) => {
      const n = Number(item.dataset.step)
      item.classList.toggle("is-current", n === step)
      item.classList.toggle("is-done", n < step)
      if (n === step) item.setAttribute("aria-current", "step")
      else item.removeAttribute("aria-current")
    })
    const last = this.stepTargets.length
    if (this.hasBackTarget) this.backTarget.disabled = step === 1
    if (this.hasNextTarget) this.nextTarget.hidden = step === last
    if (this.hasFinishTarget) this.finishTarget.hidden = step !== last
    if (step === last) this.fillSummary()
  }

  next(event) {
    event?.preventDefault()
    if (!this.validateStep(this.currentStep)) return
    this.showStep(Math.min(this.currentStep + 1, this.stepTargets.length))
    this.focusFirstField()
  }

  back(event) {
    event?.preventDefault()
    this.showStep(Math.max(this.currentStep - 1, 1))
    this.focusFirstField()
  }

  submitWizard(event) {
    if (this.currentStep !== this.stepTargets.length) {
      event.preventDefault()
      this.next()
      return
    }
    for (let step = 1; step <= this.stepTargets.length; step++) {
      if (!this.validateStep(step)) {
        event.preventDefault()
        this.showStep(step)
        return
      }
    }
  }

  submitTabs(event) {
    for (const pane of this.tabPaneTargets) {
      if (!this.validatePane(pane)) {
        event.preventDefault()
        this.showTab(pane.dataset.tab)
        return
      }
    }
  }

  validateStep(step) {
    const pane = this.stepTargets.find((p) => Number(p.dataset.step) === step)
    if (!pane) return true
    let ok = this.validatePane(pane)
    // A series needs at least one date.
    if (step === 2 && this.kind() === "series") {
      const dated = [...pane.querySelectorAll(".enc-row__date")].some((input) => input.value)
      if (!dated) {
        ok = false
        const firstRow = pane.querySelector(".enc-row")
        firstRow?.classList.add("has-error")
        firstRow?.querySelector(".enc-row__date")?.focus()
      }
    }
    return ok
  }

  // Checks the enabled, visible required fields in a pane; outlines and focuses the first problem.
  validatePane(pane) {
    let firstBad = null
    pane.querySelectorAll("input, select, textarea").forEach((field) => {
      if (field.disabled || field.type === "hidden") return
      // Series rows: an empty row is fine (it is ignored); only check rows with something in them.
      const row = field.closest(".enc-row")
      if (row && !row.querySelector(".enc-row__date").value && !row.querySelector(".enc-row__title").value) {
        row.classList.remove("has-error")
        return
      }
      const valid = field.checkValidity()
      const wrapper = field.closest(".enc-field, .enc-row")
      wrapper?.classList.toggle("has-error", !valid)
      if (!valid && !firstBad) firstBad = field
    })
    if (firstBad) {
      firstBad.focus()
      return false
    }
    return true
  }

  kind() {
    return this.element.querySelector("input[name='codex_event[kind]']:checked")?.value || "event"
  }

  focusFirstField() {
    const pane = this.stepTargets.find((p) => !p.hidden)
    pane?.querySelector("input:not([type=hidden]):not([disabled]), select, textarea")?.focus({ preventScroll: true })
  }

  fillSummary() {
    if (!this.hasSummaryTarget) return
    const value = (name) => this.formTarget.querySelector(`[name='codex_event[${name}]']:not([disabled])`)
    const checked = (name) => this.formTarget.querySelector(`input[type=checkbox][name='codex_event[${name}]']:not([disabled])`)?.checked
    const typeSelect = value("event_type")
    const rows = [
      ["Create", this.kind() === "series" ? "Series" : "Event"],
      ["Title", value("title")?.value || "(none)"],
      ["Type", typeSelect?.selectedOptions[0]?.textContent || ""]
    ]
    if (this.kind() === "series") {
      const dates = [...this.formTarget.querySelectorAll(".enc-row__date")].filter((i) => i.value).map((i) => this.scLabel(i.value))
      rows.push(["Dates", dates.length ? `${dates.length}: ${dates.join("; ")}` : "(none)"])
      rows.push(["Join all", checked("must_join_all") ? "Yes" : "No"])
    } else {
      const start = value("start_date")?.value
      rows.push(["When", start ? this.scLabel(start) : "(none)"])
    }
    rows.push(["Sign-ups", checked("open") ? "Open" : "Closed"])
    const max = value("maximum_attendees")?.value
    if (max) rows.push(["Max captains", `${max} ships (crew unlimited)`])
    const keyword = value("keyword_required")?.value
    if (keyword) rows.push(["Ship keyword", keyword])
    this.summaryTarget.replaceChildren(...rows.flatMap(([term, detail]) => {
      const dt = document.createElement("dt")
      dt.textContent = term
      const dd = document.createElement("dd")
      dd.textContent = detail
      return [dt, dd]
    }))
  }

  // Clear a field's red outline as soon as it becomes valid.
  fieldInput(event) {
    const field = event.target
    if (!(field instanceof HTMLInputElement || field instanceof HTMLSelectElement || field instanceof HTMLTextAreaElement)) return
    const wrapper = field.closest(".enc-field, .enc-row")
    if (wrapper?.classList.contains("has-error") && field.checkValidity()) {
      wrapper.classList.remove("has-error")
      wrapper.querySelector(".enc-field__error")?.remove()
    }
  }

  // ---- series date rows ---------------------------------------------------------------------

  addRow(event) {
    event?.preventDefault()
    const max = Number(this.rowsTarget.dataset.max) || 52
    if (this.rowsTarget.children.length >= max) return
    const row = this.rowTemplateTarget.content.firstElementChild.cloneNode(true)
    this.rowsTarget.append(row)
    this.updateRowCount()
    row.querySelector(".enc-row__date")?.focus()
  }

  removeRow(event) {
    event.preventDefault()
    const row = event.currentTarget.closest(".enc-row")
    if (this.rowsTarget.children.length > 1) row.remove()
    else row.querySelectorAll("input").forEach((input) => { input.value = "" })
    this.updateRowCount()
  }

  updateRowCount() {
    if (!this.hasRowsTarget || !this.hasRowCountTarget) return
    const max = Number(this.rowsTarget.dataset.max) || 52
    const count = this.rowsTarget.children.length
    this.rowCountTarget.textContent = `${count} of ${max} rows`
    if (this.hasAddRowTarget && this.kind() === "series") this.addRowTarget.disabled = count >= max
  }

  // ---- live SC date preview -----------------------------------------------------------------

  preview(event) {
    const input = event.currentTarget
    const preview = input.closest(".enc-field__control, .enc-row")?.querySelector("[data-sc-preview]")
    if (preview) this.updatePreview(preview, input)
    input.closest(".enc-field, .enc-row")?.classList.remove("has-error")
  }

  // "= Jan 10, 2956 · 8:00 PM EST" plus a small "(01:00 UTC)".
  updatePreview(preview, input = preview.closest(".enc-field__control, .enc-row")?.querySelector("input[type=datetime-local]")) {
    preview.replaceChildren()
    const instant = input?.value ? this.instantFor(input.value) : null
    if (!instant) return
    preview.append(`= ${this.scLabel(input.value)} `)
    const utc = document.createElement("span")
    utc.className = "enc-sc-preview__utc"
    utc.textContent = `(${instant.toISOString().slice(11, 16)} UTC)`
    preview.append(utc)
  }

  // The form's time zone: the zone its datetime-local values are typed in (the viewer's).
  formZone() {
    return this.hasFormTarget && this.formTarget.dataset.timeZone ? this.formTarget.dataset.timeZone : undefined
  }

  // "2026-01-10T20:00" typed in the form's zone -> the Date (UTC instant) it means. Uses the
  // zone's offset on that date, so daylight saving is respected.
  instantFor(value) {
    const m = /^(\d{4,})-(\d{2})-(\d{2})T(\d{2}):(\d{2})/.exec(value)
    if (!m) return null
    const guess = Date.UTC(Number(m[1]), Number(m[2]) - 1, Number(m[3]), Number(m[4]), Number(m[5]))
    const zone = this.formZone()
    if (!zone) return new Date(Number(m[1]), Number(m[2]) - 1, Number(m[3]), Number(m[4]), Number(m[5]))
    const first = this.zoneOffset(guess, zone)
    let instant = guess - first
    const second = this.zoneOffset(instant, zone)
    if (second !== first) instant = guess - second
    return new Date(instant)
  }

  // Milliseconds the zone is ahead of UTC at a given instant.
  zoneOffset(ms, zone) {
    const p = {}
    for (const part of new Intl.DateTimeFormat("en-US", {
      timeZone: zone, hourCycle: "h23", year: "numeric", month: "2-digit", day: "2-digit",
      hour: "2-digit", minute: "2-digit", second: "2-digit"
    }).formatToParts(new Date(ms))) p[part.type] = part.value
    const asUtc = Date.UTC(Number(p.year), Number(p.month) - 1, Number(p.day), Number(p.hour) % 24, Number(p.minute), Number(p.second))
    return asUtc - Math.floor(ms / 1000) * 1000
  }

  // "2026-01-10T20:00" -> "Jan 10, 2956 · 8:00 PM EST" (in the form's zone, SC year).
  scLabel(value) {
    const instant = this.instantFor(value)
    if (!instant) return value
    const p = {}
    for (const part of new Intl.DateTimeFormat("en-US", {
      timeZone: this.formZone(), year: "numeric", month: "short", day: "numeric",
      hour: "numeric", minute: "2-digit", hour12: true, timeZoneName: "short"
    }).formatToParts(instant)) p[part.type] = part.value
    const zone = /^GMT[+-]/.test(p.timeZoneName || "") ? p.timeZoneName.replace("GMT", "UTC") : p.timeZoneName
    return `${p.month} ${p.day}, ${Number(p.year) + (this.offsetValue || 0)} · ${p.hour}:${p.minute} ${p.dayPeriod} ${zone}`
  }

  // ---- edit tabs ----------------------------------------------------------------------------

  selectTab(event) {
    event.preventDefault()
    this.showTab(event.currentTarget.dataset.tab)
  }

  showTab(name) {
    this.tabTargets.forEach((tab) => {
      const active = tab.dataset.tab === name
      tab.classList.toggle("is-active", active)
      tab.setAttribute("aria-selected", String(active))
      tab.tabIndex = active ? 0 : -1
    })
    this.tabPaneTargets.forEach((pane) => { pane.hidden = pane.dataset.tab !== name })
  }

  // ---- delete confirmation (inside the panel, no browser dialog) ---------------------------

  confirmDelete(event) {
    event.preventDefault()
    this.confirmTarget.hidden = false
    this.confirmTarget.querySelector("button.enc-btn--default")?.focus()
  }

  cancelDelete(event) {
    event?.preventDefault()
    this.confirmTarget.hidden = true
  }
}
