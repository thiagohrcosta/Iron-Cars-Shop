import { Controller } from "@hotwired/stimulus"

const STORAGE_KEY = "iron-cars-favorites"

// Remembers saved vehicles in this browser.
export default class extends Controller {
  static values = { id: Number }

  connect() {
    this.render(this.saved.has(this.idValue))
  }

  toggle() {
    const saved = this.saved
    if (!saved.delete(this.idValue)) saved.add(this.idValue)
    localStorage.setItem(STORAGE_KEY, JSON.stringify([ ...saved ]))
    this.render(saved.has(this.idValue))
  }

  render(pressed) {
    this.element.setAttribute("aria-pressed", String(pressed))
  }

  get saved() {
    try {
      return new Set(JSON.parse(localStorage.getItem(STORAGE_KEY)))
    } catch {
      return new Set()
    }
  }
}
