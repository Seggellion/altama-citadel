import { Controller } from "@hotwired/stimulus"

// Org event details popup (codex/_timeline_event_popup): close it and switch between the
// details and the edit form. Opening is done by codex_timeline#openOrgEvent.
export default class extends Controller {
  static targets = ["event_popup", "event_editor", "event_details"]

  event_popup(event) {
    event?.preventDefault()
    this.event_popupTarget.hidden = false
  }

  close_event_popup(event) {
    event?.preventDefault()
    this.event_popupTarget.hidden = true
  }

  toggle_edit(event) {
    event?.preventDefault()
    const editing = this.event_editorTarget.hidden
    this.event_editorTarget.hidden = !editing
    this.event_detailsTarget.hidden = editing
  }
}
