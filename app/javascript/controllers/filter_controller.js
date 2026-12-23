import { Controller } from "@hotwired/stimulus"

// Hides the items whose text (or data-filter-text) doesn't contain what was typed.
export default class extends Controller {
  static targets = ["item"]

  apply({ target }) {
    const text = target.value.trim().toLowerCase()
    this.itemTargets.forEach((item) => { item.hidden = !(item.dataset.filterText || item.textContent).toLowerCase().includes(text) })
  }
}
