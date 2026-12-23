import { Controller } from "@hotwired/stimulus"

// Moves each layer by its data-depth (in pixels) as the pointer and the page move.
// Uses the `translate` property, so CSS animations stay free to use `transform`.
export default class extends Controller {
  static targets = ["layer"]

  connect() {
    this.pointer = { x: 0, y: 0 }
    this.current = { x: 0, y: 0, scroll: null }
    this.abort = new AbortController()
    this.observer = new IntersectionObserver(([ entry ]) => this.toggle(entry.isIntersecting))
    this.observer.observe(this.element)
    this.still = matchMedia("(prefers-reduced-motion: reduce)").matches
    if (this.still) return

    const options = { passive: true, signal: this.abort.signal }
    if (matchMedia("(hover: hover)").matches) window.addEventListener("pointermove", this.follow, options)
    window.addEventListener("scroll", this.schedule, options)
  }

  disconnect() {
    this.abort.abort()
    this.observer.disconnect()
    cancelAnimationFrame(this.frame)
    this.frame = null
  }

  toggle(visible) {
    this.visible = visible
    this.element.classList.toggle("is-offscreen", !visible)
    this.schedule()
  }

  follow = ({ clientX, clientY }) => {
    this.pointer = { x: 0.5 - clientX / innerWidth, y: 0.5 - clientY / innerHeight }
    this.schedule()
  }

  schedule = () => {
    if (this.visible && !this.still) this.frame ??= requestAnimationFrame(this.render)
  }

  render = () => {
    this.frame = null
    const { top, height } = this.element.getBoundingClientRect()
    const scroll = (top + height / 2) / innerHeight - 0.5
    const moving = [
      this.ease("x", this.pointer.x),
      this.ease("y", this.pointer.y),
      this.ease("scroll", scroll)
    ].some(Boolean)

    const { x, y } = this.current
    this.layerTargets.forEach((layer) => {
      const depth = Number(layer.dataset.depth)
      layer.style.translate = `${(x * depth).toFixed(2)}px ${((y * 0.4 + this.current.scroll) * depth).toFixed(2)}px`
    })

    if (moving) this.schedule()
  }

  ease(axis, target) {
    const from = this.current[axis] ?? target
    const settled = Math.abs(target - from) < 0.001
    this.current[axis] = settled ? target : from + (target - from) * 0.12
    return !settled
  }
}
