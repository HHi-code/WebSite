import { Controller } from "@hotwired/stimulus"

const THEMES = ["dark", "light"]
const STORAGE_KEY = "medialibrary-theme"

export default class extends Controller {
  static targets = ["toggle"]

  connect() {
    this.updateToggle(document.documentElement.dataset.theme || "dark")
  }

  toggle() {
    const currentTheme = document.documentElement.dataset.theme || "dark"
    const nextTheme = currentTheme === "light" ? "dark" : "light"

    document.documentElement.dataset.theme = nextTheme
    this.updateToggle(nextTheme)

    try {
      localStorage.setItem(STORAGE_KEY, nextTheme)
    } catch (_) {
      // The theme still applies for the current page when storage is unavailable.
    }
  }

  updateToggle(theme) {
    const normalizedTheme = THEMES.includes(theme) ? theme : "dark"
    this.toggleTarget.setAttribute("aria-checked", normalizedTheme === "light" ? "true" : "false")
    this.toggleTarget.setAttribute(
      "aria-label",
      normalizedTheme === "light" ? "Переключить на тёмную тему" : "Переключить на светлую тему"
    )
  }
}
