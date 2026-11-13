import { Controller } from "@hotwired/stimulus"

const ALLOWED_TYPES = ["image/jpeg", "image/png", "image/webp"]
const MAX_FILE_SIZE = 5 * 1024 * 1024

export default class extends Controller {
  static targets = ["input", "image", "fallback", "removeImage", "ratingStars", "ratingValue", "ratingInput"]

  connect() {
    this.currentRating = parseInt(this.ratingInputTarget.value, 10) || 0
    this.previewUrl = null
    if (this.hasRemoveImageTarget && this.removeImageTarget.checked) this.toggleRemoveImage()
  }

  disconnect() {
    this.releasePreviewUrl()
  }

  preview() {
    const file = this.inputTarget.files[0]
    if (!file) return

    if (!ALLOWED_TYPES.includes(file.type) || file.size > MAX_FILE_SIZE) {
      this.inputTarget.value = ""
      return
    }

    this.releasePreviewUrl()
    this.previewUrl = URL.createObjectURL(file)
    this.imageTarget.src = this.previewUrl
    this.imageTarget.hidden = false
    this.fallbackTarget.hidden = true
    if (this.hasRemoveImageTarget) this.removeImageTarget.checked = false
  }

  hoverRating(event) {
    this.highlightStars(parseInt(event.currentTarget.dataset.rating, 10))
  }

  restoreRating() {
    this.highlightStars(this.currentRating)
  }

  setRating(event) {
    this.currentRating = parseInt(event.currentTarget.dataset.rating, 10)
    this.ratingInputTarget.value = this.currentRating
    this.ratingValueTarget.textContent = this.currentRating
    this.highlightStars(this.currentRating)
  }

  toggleRemoveImage() {
    if (!this.hasRemoveImageTarget) return
    if (this.removeImageTarget.checked && !this.inputTarget.files[0]) {
      this.imageTarget.hidden = true
      this.fallbackTarget.hidden = false
    }
  }

  highlightStars(count) {
    this.ratingStarsTarget.querySelectorAll(".rating-star").forEach((star, index) => {
      star.classList.toggle("star-active", index < count)
    })
  }

  releasePreviewUrl() {
    if (!this.previewUrl) return
    URL.revokeObjectURL(this.previewUrl)
    this.previewUrl = null
  }
}
