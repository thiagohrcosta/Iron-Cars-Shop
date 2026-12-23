import { Controller } from "@hotwired/stimulus"

const LONGEST_WAIT = 6000

// Holds the CSS intro until its images have arrived, so a slow connection still sees it.
export default class extends Controller {
  static targets = ["image"]
  static classes = ["ready"]

  async connect() {
    const images = this.imageTargets.map((image) => image.decode().catch(() => {}))
    const timeout = new Promise((resolve) => setTimeout(resolve, LONGEST_WAIT))

    await Promise.race([ Promise.all(images), timeout ])
    this.element.classList.add(this.readyClass)
  }
}
