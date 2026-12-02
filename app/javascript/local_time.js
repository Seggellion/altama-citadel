// Re-formats <time datetime="…UTC…" data-local="…"> elements in the browser's own time zone, so
// event times are right even on a first visit, before the server knows the viewer's zone (the
// server renders them in the zone from the `tz` cookie, or the org zone). Formats match
// Codex::EventTime on the server:
//   data-local="datetime"     "Sat, Jan 10, 2026 · 8:00 PM EST"
//   data-local="sc-datetime"  "Jan 10, 2956 · 8:00 PM EST"   (data-sc-offset: years to add)
//   data-local="date"         "Jan 10"
//   data-local="time"         "8:00 PM EST"

function parts(date, options) {
  const out = {}
  for (const part of new Intl.DateTimeFormat("en-US", options).formatToParts(date)) out[part.type] = part.value
  return out
}

function clock(date) {
  const p = parts(date, { hour: "numeric", minute: "2-digit", hour12: true, timeZoneName: "short" })
  const zone = /^GMT[+-]/.test(p.timeZoneName || "") ? p.timeZoneName.replace("GMT", "UTC") : p.timeZoneName
  return `${p.hour}:${p.minute} ${p.dayPeriod} ${zone}`.trim()
}

export function formatLocal(date, style, scOffset = 0) {
  const p = parts(date, { weekday: "short", month: "short", day: "numeric", year: "numeric" })
  switch (style) {
    case "sc-datetime": return `${p.month} ${p.day}, ${Number(p.year) + scOffset} · ${clock(date)}`
    case "date": return `${p.month} ${p.day}`
    case "time": return clock(date)
    default: return `${p.weekday}, ${p.month} ${p.day}, ${p.year} · ${clock(date)}`
  }
}

export function localizeTimes(root = document) {
  root.querySelectorAll("time[data-local]").forEach((el) => {
    const date = new Date(el.getAttribute("datetime"))
    if (isNaN(date)) return
    el.textContent = formatLocal(date, el.dataset.local, Number(el.dataset.scOffset) || 0)
  })
}

for (const name of ["DOMContentLoaded", "turbo:load", "turbo:frame-load", "turbo:render"]) {
  document.addEventListener(name, (event) => localizeTimes(event.target instanceof Element ? event.target : document))
}
if (document.readyState !== "loading") localizeTimes()
