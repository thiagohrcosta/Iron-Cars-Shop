import { Controller } from "@hotwired/stimulus"

// Copies the text of the source target and confirms on the button.
export default class extends Controller {
  static targets = ["source", "button"]

  async copy() {
    await navigator.clipboard.writeText(this.sourceTarget.textContent.trim())
    const label = this.buttonTarget.textContent
    this.buttonTarget.textContent = "Copied!"
    setTimeout(() => { this.buttonTarget.textContent = label }, 2000)
  }
}
