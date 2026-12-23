import { Controller } from "@hotwired/stimulus"

// Opens a <dialog> rendered by the server as a modal: focus stays inside and Esc closes it.
export default class extends Controller {
  connect() {
    this.element.close()
    this.element.showModal()
  }
}
