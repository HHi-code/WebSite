import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static targets = ["image", "fallback"]

  fallback() {
    if (this.hasImageTarget) this.imageTarget.hidden = true
    if (this.hasFallbackTarget) this.fallbackTarget.hidden = false
  }
}
