import { Controller } from "@hotwired/stimulus"

// Offers only the models of the chosen brand. The models come grouped by brand from the server.
export default class extends Controller {
  static targets = [ "brand", "model" ]

  connect() {
    this.narrow()
  }

  narrow() {
    const brand = this.brandTarget.value && this.brandTarget.selectedOptions[0].label

    this.modelTarget.querySelectorAll("optgroup").forEach((group) => {
      group.hidden = group.disabled = brand !== "" && group.label !== brand
    })

    if (this.modelTarget.selectedOptions[0]?.closest("optgroup")?.hidden) this.modelTarget.value = ""
  }

  submit() {
    this.element.requestSubmit()
  }
}
