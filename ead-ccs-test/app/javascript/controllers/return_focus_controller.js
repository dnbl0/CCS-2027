import { Controller } from "@hotwired/stimulus"

// Puts keyboard focus back on a control whose form reloads the page (the "With a digital asset" switch,
// NexusCcs::DigitalAssetSwitchComponent), so a keyboard or screen reader user stays where they were rather than at the
// top of the page. On submit it notes the control's id (sessionStorage, for the next page only); on the next page the same
// control takes focus. A page reached any other way is left alone.
const KEY = "ccs.return-focus"

export default class extends Controller {
  static targets = ["control"]

  connect() {
    let id = null
    try {
      id = sessionStorage.getItem(KEY)
      sessionStorage.removeItem(KEY)
    } catch (_) { return }
    if (!id || !this.hasControlTarget || this.controlTarget.id !== id) return

    this.controlTarget.focus({ preventScroll: true })
    // Set again a moment later, in case the page loader coming off took it (as filter_state_controller.js does)
    setTimeout(() => {
      if (document.activeElement !== this.controlTarget) this.controlTarget.focus({ preventScroll: true })
    }, 150)
  }

  remember() {
    try { sessionStorage.setItem(KEY, this.controlTarget.id) } catch (_) { /* storage blocked: focus starts at the top */ }
  }
}
