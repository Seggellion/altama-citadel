import { Controller } from "@hotwired/stimulus"

// Event invite page (codex/invite.html.erb): shows the start time in the viewer's own time zone,
// ticks the countdown, enables "Join Event" once the form is complete and checks the RSI handle.
// Without JavaScript the page still works: times stay in UTC and the form uses browser validation.
export default class extends Controller {
  static targets = ["localDate", "localDateTime", "utcNote", "countdown", "form", "submit", "rsi", "rsiStatus"]
  static values = { start: String }

  connect() {
    this.start = this.startValue ? new Date(this.startValue) : null
    if (this.start && !isNaN(this.start)) {
      this.showLocalTimes()
      this.tick()
      this.timer = setInterval(() => this.tick(), 1000)
    }
    this.validate()
  }

  disconnect() {
    clearInterval(this.timer)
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
