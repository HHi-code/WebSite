import { Controller } from "@hotwired/stimulus"

const ALLOWED_TYPES = ["image/jpeg", "image/png", "image/webp"]
const MAX_FILE_SIZE = 5 * 1024 * 1024

export default class extends Controller {
  static targets = ["input", "image", "fallback", "error"]

  connect() {
    this.previewUrl = null
  }

  disconnect() {
    this.releasePreviewUrl()
  }

  chooseFile() {
    this.inputTarget.click()
  }

  preview() {
    const file = this.inputTarget.files[0]
    if (!file) return

    if (!ALLOWED_TYPES.includes(file.type)) {
      this.showError("Выберите изображение JPEG, PNG или WebP.")
      this.inputTarget.value = ""
      return
    }

    if (file.size > MAX_FILE_SIZE) {
      this.showError("Размер фотографии не должен превышать 5 МБ.")
      this.inputTarget.value = ""
      return
    }

    this.errorTarget.hidden = true
    this.releasePreviewUrl()
    this.previewUrl = URL.createObjectURL(file)
    this.imageTarget.src = this.previewUrl
    this.imageTarget.hidden = false
    this.fallbackTarget.hidden = true
  }

  showError(message) {
    this.errorTarget.textContent = message
    this.errorTarget.hidden = false
  }

  releasePreviewUrl() {
    if (!this.previewUrl) return

    URL.revokeObjectURL(this.previewUrl)
    this.previewUrl = null
  }
}
