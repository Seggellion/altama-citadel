import { Controller } from "@hotwired/stimulus"

// Event invite page (codex/invite.html.erb): shows the start time in the viewer's own time zone,
// ticks the countdown, enables "Join Event" once the form is complete and checks the RSI handle.
// Without JavaScript the page still works: times stay in UTC and the form uses browser validation.
export default class extends Controller {
  static targets = ["localDate", "localDateTime", "utcNote", "countdown", "form", "submit", "rsi", "rsiStatus",
                    "window", "titlebar"]
  static values = { start: String, moveOnAt: String, nextUrl: String,
                    dragKey: { type: String, default: "invite_window_offset" } }

  connect() {
    this.start = this.startValue ? new Date(this.startValue) : null
    if (this.start && !isNaN(this.start)) {
      this.wasUpcoming = Date.now() < this.start
      this.showLocalTimes()
      this.tick()
      this.timer = setInterval(() => this.tick(), 1000)
    }
    this.watchSchedule()
    this.validate()
    this.onDragMove = this.dragMove.bind(this)
    this.onDragEnd = this.endDrag.bind(this)
    this.onResize = () => this.applyOffset(this.offset)
    window.addEventListener("resize", this.onResize)
    this.restorePosition()
  }

  disconnect() {
    clearInterval(this.timer)
    clearInterval(this.scheduleTimer)
    window.removeEventListener("resize", this.onResize)
    this.endDrag()
  }

  // ---- Dragging the window by its title bar (like the desktop's windows) ----
  // The window keeps its place in the page flow and is shifted with a transform, so the page
  // still scrolls normally when the window is taller than the screen. Off on phone widths.

  get draggable() {
    return this.hasWindowTarget && window.matchMedia("(min-width: 761px)").matches
  }

  startDrag(event) {
    if (!this.draggable || event.button !== 0 || event.target.closest("a, button")) return
    event.preventDefault()
    const offset = this.offset || { x: 0, y: 0 }
    this.drag = { x: event.clientX - offset.x, y: event.clientY - offset.y }
    document.body.classList.add("dragging")
    document.addEventListener("pointermove", this.onDragMove)
    document.addEventListener("pointerup", this.onDragEnd)
    document.addEventListener("pointercancel", this.onDragEnd)
  }

  dragMove(event) {
    if (!this.drag) return
    this.applyOffset({ x: event.clientX - this.drag.x, y: event.clientY - this.drag.y })
  }

  endDrag() {
    if (!this.drag) return
    this.drag = null
    document.body.classList.remove("dragging")
    document.removeEventListener("pointermove", this.onDragMove)
    document.removeEventListener("pointerup", this.onDragEnd)
    document.removeEventListener("pointercancel", this.onDragEnd)
    try { localStorage.setItem(this.dragKeyValue, JSON.stringify(this.offset || { x: 0, y: 0 })) } catch (_e) {}
  }

  restorePosition() {
    if (!this.draggable) return
    try {
      const saved = JSON.parse(localStorage.getItem(this.dragKeyValue) || "null")
      if (saved && Number.isFinite(saved.x) && Number.isFinite(saved.y)) this.applyOffset(saved)
    } catch (_e) {}
  }

  // Keep at least part of the title bar on screen so the window can always be grabbed again.
  applyOffset(offset) {
    if (!this.hasWindowTarget) return
    if (!offset || !this.draggable) {
      this.offset = null
      this.windowTarget.style.transform = ""
      return
    }
    const current = this.offset || { x: 0, y: 0 }
    const rect = this.windowTarget.getBoundingClientRect()
    const baseLeft = rect.left - current.x
    const baseTop = rect.top - current.y
    const grip = 120
    const x = Math.min(Math.max(offset.x, grip - rect.width - baseLeft), window.innerWidth - grip - baseLeft)
    const y = Math.min(Math.max(offset.y, -baseTop), window.innerHeight - 40 - baseTop)
    this.offset = { x, y }
    this.windowTarget.style.transform = x || y ? `translate(${x}px, ${y}px)` : ""
  }

  showLocalTimes() {
    const zone = new Intl.DateTimeFormat(undefined, { timeZoneName: "short" })
      .formatToParts(this.start).find((p) => p.type === "timeZoneName")?.value || ""
    const time = this.start.toLocaleTimeString(undefined, { hour: "numeric", minute: "2-digit" })
    if (this.hasLocalDateTarget) {
      const day = this.start.toLocaleDateString(undefined, { weekday: "short", month: "short", day: "numeric", year: "numeric" })
      this.localDateTarget.textContent = `${day} · ${time} ${zone}`.trim()
    }
    if (this.hasLocalDateTimeTarget) {
      const day = this.start.toLocaleDateString(undefined, { weekday: "long", month: "long", day: "numeric", year: "numeric" })
      this.localDateTimeTarget.textContent = `${day} at ${time} ${zone}`.trim()
    }
    if (this.hasUtcNoteTarget && !/UTC|GMT$/.test(zone)) {
      const utc = this.start.toISOString().slice(11, 16)
      this.utcNoteTarget.textContent = `${utc} UTC`
      this.utcNoteTarget.hidden = false
    }
  }

  // A page left open across the start reloads once the event starts (the server then closes
  // sign-ups), and two hours later moves on to the next event in the series (nextUrl), so the
  // countdown is always for the event people are heading for. Checked on an interval rather than
  // one long setTimeout, which breaks past ~24 days and drifts while the laptop sleeps.
  watchSchedule() {
    const moveOnAt = this.moveOnAtValue ? new Date(this.moveOnAtValue) : null
    const hasMoveOn = moveOnAt && !isNaN(moveOnAt) && this.nextUrlValue
    if (!this.wasUpcoming && !hasMoveOn) return
    const check = () => {
      const now = Date.now()
      if (hasMoveOn && now >= moveOnAt) {
        clearInterval(this.scheduleTimer)
        window.location.replace(this.nextUrlValue)
      } else if (this.wasUpcoming && now >= this.start) {
        this.wasUpcoming = false
        if (!hasMoveOn) clearInterval(this.scheduleTimer)
        window.location.reload()
      }
    }
    this.scheduleTimer = setInterval(check, 5000)
  }

  tick() {
    if (!this.hasCountdownTarget) return
    let s = Math.floor((this.start - Date.now()) / 1000)
    if (s <= 0) {
      this.countdownTarget.textContent = "Underway"
      clearInterval(this.timer)
      return
    }
    const d = Math.floor(s / 86400); s -= d * 86400
    const h = Math.floor(s / 3600); s -= h * 3600
    const m = Math.floor(s / 60); s -= m * 60
    const pad = (n) => String(n).padStart(2, "0")
    this.countdownTarget.textContent = d > 0
      ? `${d}d ${pad(h)}h ${pad(m)}m ${pad(s)}s`
      : `${pad(h)}:${pad(m)}:${pad(s)}`
  }

  validate() {
    if (!this.hasFormTarget || !this.hasSubmitTarget) return
    this.submitTarget.disabled = !this.formTarget.checkValidity()
  }

  async verifyHandle() {
    if (!this.hasRsiTarget || !this.hasRsiStatusTarget) return
    const handle = this.rsiTarget.value.trim()
    if (!handle) { this.rsiStatusTarget.textContent = ""; return }
    if (handle === this.lastHandle) return
    this.lastHandle = handle
    this.rsiStatusTarget.textContent = "Checking RSI…"
    try {
      const res = await fetch(`/verify_username?rsi_username=${encodeURIComponent(handle)}`, { headers: { Accept: "application/json" } })
      const data = res.ok ? await res.json() : null
      if (this.rsiTarget.value.trim() !== handle) return
      this.rsiStatusTarget.textContent = data?.exists
        ? "✓ Citizen found on RSI"
        : "Couldn't find that handle on RSI. Double-check the spelling."
    } catch (_e) {
      this.rsiStatusTarget.textContent = ""
    }
  }
}
