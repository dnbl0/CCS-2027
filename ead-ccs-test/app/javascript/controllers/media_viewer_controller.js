import { Controller } from "@hotwired/stimulus"

// A record's media: the "Media metadata" panel (opened by the "Media information" button, closed by its own button or Esc, with
// focus going to the panel's close button and back to the opening button), full screen for the media section, and the
// thumbnails swapping the large image. Without JavaScript the panel stays closed, the thumbnails are links to
// the full-size images, and the full screen button never appears.
//
// The panel is always rendered (never [hidden]/display:none): it is an absolutely positioned child of the
// stage's flex layout, and toggling a flex child's display briefly counted it back into the stage's
// justify-content centring, jolting the large image. Opening and closing it only ever toggles the "is-open"
// class (transform/visibility, both paint-only) and aria-hidden, which never touches that layout.
export default class extends Controller {
  static targets = [ "stage", "image", "panel", "infoButton", "fullscreenButton", "fullscreenLabel", "thumbnail" ]

  connect() {
    this.onKey = (event) => { if (event.key === "Escape" && this.isOpen) this.closePanel() }
    this.onFullscreen = () => this.syncFullscreen()
    this.element.addEventListener("keydown", this.onKey)
    document.addEventListener("fullscreenchange", this.onFullscreen)
    if (this.hasFullscreenButtonTarget && document.fullscreenEnabled) this.fullscreenButtonTarget.hidden = false
  }

  disconnect() {
    this.element.removeEventListener("keydown", this.onKey)
    document.removeEventListener("fullscreenchange", this.onFullscreen)
  }

  get isOpen() {
    return this.hasPanelTarget && this.panelTarget.classList.contains("is-open")
  }

  togglePanel() {
    this.isOpen ? this.closePanel() : this.openPanel()
  }

  openPanel() {
    this.panelTarget.classList.add("is-open")
    this.panelTarget.removeAttribute("aria-hidden")
    this.infoButtonTarget.setAttribute("aria-expanded", "true")
    this.panelTarget.querySelector("button")?.focus()
  }

  closePanel() {
    this.panelTarget.classList.remove("is-open")
    this.panelTarget.setAttribute("aria-hidden", "true")
    this.infoButtonTarget.setAttribute("aria-expanded", "false")
    this.infoButtonTarget.focus()
  }

  async toggleFullscreen() {
    try {
      if (document.fullscreenElement) await document.exitFullscreen()
      else await this.element.requestFullscreen()
    } catch (_) { /* refused: the button does nothing */ }
  }

  syncFullscreen() {
    const on = document.fullscreenElement === this.element
    this.element.classList.toggle("is-fullscreen", on)
    if (this.hasFullscreenButtonTarget) {
      const button = this.fullscreenButtonTarget
      if (this.hasFullscreenLabelTarget) this.fullscreenLabelTarget.textContent = on ? button.dataset.labelOn : button.dataset.labelOff
    }
  }

  // a thumbnail shows its large image in the band and becomes the chosen one (aria-pressed; the others are not). The image keeps its
  // is-revealed (page_loader.js) so it never fades out, and loses any is-failed of the image before it (page_loader marks a new failure)
  show(event) {
    if (event.metaKey || event.ctrlKey || event.shiftKey || event.button) return
    event.preventDefault()
    const button = event.currentTarget
    const image = this.imageTarget
    image.classList.remove("is-failed")
    image.classList.add("is-revealed")
    image.src = button.dataset.mediaViewerLarge
    image.alt = button.dataset.mediaViewerAlt
    this.thumbnailTargets.forEach((thumbnail) => thumbnail.setAttribute("aria-pressed", String(thumbnail === button)))
  }
}
