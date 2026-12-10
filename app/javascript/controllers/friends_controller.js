import { Controller } from "@hotwired/stimulus"

const SEARCH_DELAY = 250

export default class extends Controller {
  static targets = ["input", "results", "status"]
  static values = { searchUrl: String }

  connect() {
    this.timer = null
    this.requestId = 0
    this.abortController = null
  }

  disconnect() {
    clearTimeout(this.timer)
    this.abortController?.abort()
  }

  inputChanged() {
    clearTimeout(this.timer)
    this.abortController?.abort()
    this.clearResult()
    const requestId = ++this.requestId

    const username = this.inputTarget.value.trim()
    if (!username) return

    this.timer = setTimeout(() => this.search(username, requestId), SEARCH_DELAY)
  }

  async search(username, requestId) {
    this.setStatus("Ищем…")
    this.abortController = new AbortController()

    try {
      const url = new URL(this.searchUrlValue, window.location.origin)
      url.searchParams.set("username", username)
      const response = await fetch(url, {
        headers: { Accept: "application/json" },
        credentials: "same-origin",
        signal: this.abortController.signal
      })

      if (!response.ok) throw new Error(`HTTP ${response.status}`)
      const payload = await response.json()
      if (requestId !== this.requestId) return

      this.renderResult(payload.user)
    } catch (error) {
      if (error.name !== "AbortError" && requestId === this.requestId) {
        this.clearResult()
        this.setStatus("Не удалось выполнить поиск")
      }
    }
  }

  renderResult(user) {
    this.resultsTarget.replaceChildren()
    if (!user) {
      this.setStatus("")
      return
    }

    const link = document.createElement("a")
    link.className = "friend-search-result"
    link.href = user.profile_url

    if (user.avatar_url) {
      const image = document.createElement("img")
      image.className = "friend-search-result-avatar"
      image.src = user.avatar_url
      image.alt = `Аватар пользователя ${user.username}`
      link.appendChild(image)
    } else {
      const initials = document.createElement("span")
      initials.className = "friend-search-result-avatar friend-search-result-initials"
      initials.textContent = user.username.slice(0, 2).toUpperCase()
      link.appendChild(initials)
    }

    const name = document.createElement("span")
    name.className = "friend-search-result-name"
    name.textContent = user.username
    link.appendChild(name)
    this.resultsTarget.appendChild(link)
    this.setStatus("")
  }

  clearResult() {
    this.resultsTarget?.replaceChildren()
    this.setStatus("")
  }

  setStatus(text) {
    if (this.hasStatusTarget) this.statusTarget.textContent = text
  }
}
