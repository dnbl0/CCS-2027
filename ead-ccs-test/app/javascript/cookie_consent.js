// The University of Melbourne's cookie notice, exactly as unimelb.edu.au runs it (Dean, 4 Dec 2026): CookieConsent 3.1.0
// (vendor/javascript/cookieconsent.esm.js, byte-identical to the University's copy) with the University's configuration, copied
// from its Tealium tag (utag.js) unchanged, and its styling (components/uom_cookie_consent.css). It replaces the site's own CCS-471 bar.
//
// Two differences, both because this site has no Tealium:
// - mode: the University chooses "opt-out" for visitors in Australia and "opt-in" elsewhere from Tealium's location lookup. This
//   site cannot look the visitor up, so it uses the Australian experience (opt-out), the one Melbourne visitors see.
// - the University's tag also migrates its older CONSENTMGR consent cookie; this site never had one, so that step is left out.
// The site sets no advertising or personalisation cookie, so the categories change nothing it does (CookieNotice lists every cookie).
import * as CookieConsent from "vanilla-cookieconsent"

const host = window.location.hostname
const domainValue = host.endsWith(".unimelb.edu.au") ? ".unimelb.edu.au" : host

const config = {
  mode: "opt-out",
  cookie: { name: "cc_cookie", domain: domainValue, path: "/", secure: true, expiresAfterDays: 365, sameSite: "Lax" },
  disablePageInteraction: false,
  // The library hides itself from browsers driven by a program (navigator.webdriver), as on unimelb.edu.au; the system test that
  // checks the notice turns this off with Rails.configuration.x.cookie_consent_show_to_bots (layouts/_cookie_notice)
  hideFromBots: !document.querySelector("[data-cookie-consent-show-to-bots]"),
  guiOptions: {
    consentModal: { layout: "bar", position: "bottom center", flipButtons: true, equalWeightButtons: false },
    preferencesModal: { layout: "box", position: "right", flipButtons: false, equalWeightButtons: true }
  },
  categories: { necessary: { enabled: true, readOnly: true }, advertising: { enabled: true }, personalisation: { enabled: true } },
  language: {
    default: "en",
    autoDetect: "browser",
    translations: {
      en: {
        consentModal: {
          description: "This site uses and shares cookies and similar technologies to personalise your experience, advertise to you where you have opted in and provide content from third-parties as well as analyse our usage. You consent to our use of such technologies by proceeding. You can change your mind or consent choices at any time. Visit our <a href=\"https://www.unimelb.edu.au/disclaimer/online-privacy\">Privacy Statement</a> for further information.",
          acceptAllBtn: "Accept cookies",
          showPreferencesBtn: "Cookie preferences"
        },
        preferencesModal: {
          title: "Cookie preferences",
          savePreferencesBtn: "Save preferences",
          closeIconLabel: "Close modal",
          sections: [
            { description: "We recommend the use of all cookies to provide you with the optimal experience while visiting our website." },
            { title: "Functional cookies <span class=\"pm__badge\">Always Enabled</span>", description: "These are essential for basic site functionality e.g. security. They cannot be disabled. We also use anonymised analytics cookies to improve site performance. These do not identify you personally.", linkedCategory: "necessary" },
            { title: "Advertising", description: "These are used to deliver relevant ads. They may share data with advertising partners. You can also opt out via <a href=\"https://optout.aboutads.info/\" target=\"_blank\">Digital Adverting Alliance WebChoices</a> or <a href=\"https://youronlinechoices.eu/\" target=\"_blank\">Your Online Choices</a>.", linkedCategory: "advertising" },
            { title: "Personalisation", description: "The help us tailor content and improve your experience based on site usage. They do not track you across unrelated websites.", linkedCategory: "personalisation" }
          ]
        }
      }
    }
  },
  // As the University's tag: every category of the preferences panel opens expanded
  onModalShow: ({ modalName }) => {
    if (modalName !== "preferencesModal") return
    requestAnimationFrame(() => {
      const preferencesModal = document.querySelector("#cc-main .pm")
      if (!preferencesModal) return
      preferencesModal.querySelectorAll('button[aria-expanded="false"]').forEach((button) => button.click())
    })
  }
}

// Off only in the test environment's pages (layouts/_cookie_notice), so it never covers a page under test
if (!document.querySelector("[data-cookie-consent-off]")) CookieConsent.run(config)

// Turbo swaps <body> on each visit, which would take the library's #cc-main (and an open notice or panel) with it: carry it over to
// the new page, so the notice stays until it is answered, as on a site whose every page loads in full.
document.addEventListener("turbo:before-render", (event) => {
  const main = document.getElementById("cc-main")
  if (main && event.detail.newBody && !event.detail.newBody.contains(main)) event.detail.newBody.appendChild(main)
})

export default CookieConsent
