import { Controller } from "@hotwired/stimulus"

// Verify RSI handle page (app/views/rsi_verifications/show.html.erb): copies the bio code.
export default class extends Controller {
  static targets = ["code", "copyButton"]

  select() {
    this.codeTarget.select()
  }

  async copy() {
    const button = this.copyButtonTarget
    try {
      await navigator.clipboard.writeText(this.codeTarget.value)
    } catch (_) {
      this.codeTarget.select()
      document.execCommand("copy")
    }
    button.textContent = "Copied"
    clearTimeout(this.resetTimer)
    this.resetTimer = setTimeout(() => { button.textContent = "Copy" }, 1500)
  }
}
