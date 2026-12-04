require "application_system_test_case"

# The cookie notice is the University of Melbourne's own (Dean, 4 Dec 2026): CookieConsent 3.1.0 with the University's configuration
# and styling, as on unimelb.edu.au. The library hides itself from browsers driven by a program, so this test asks to see it.
class CookieConsentTest < ApplicationSystemTestCase
  BAR = "#cc-main .cm.cm--bar".freeze
  PANEL = "#cc-main .pm.pm--box".freeze

  setup do
    Rails.configuration.x.cookie_consent_show_to_bots = true
    page.driver.set_cookie("country_acknowledged", "1")
  end

  teardown { Rails.configuration.x.cookie_consent_show_to_bots = nil }

  def consent = page.evaluate_script("(() => { const c = document.cookie.split('; ').find((p) => p.startsWith('cc_cookie=')); return c ? JSON.parse(decodeURIComponent(c.slice(10))) : null })()")

  def style(selector, property) = page.evaluate_script("getComputedStyle(document.querySelector(#{selector.to_json}))[#{property.to_json}]")

  test "a first visit shows the University's bar at the foot of the window: its words, its two buttons, its look" do
    visit "/help"

    assert_selector "#{BAR}.cm--bottom[role=dialog]"
    within(BAR) do
      assert_text "This site uses and shares cookies and similar technologies to personalise your experience"
      assert_link "Privacy Statement", href: "https://www.unimelb.edu.au/disclaimer/online-privacy"
      assert_button "Accept cookies"
      assert_button "Cookie preferences"
    end
    assert_equal "rgb(0, 15, 70)", style("#cc-main .cm", "backgroundColor")
    assert_includes style("#cc-main .cm", "fontFamily"), "Arial"
    assert_equal "rgb(179, 195, 171)", style("#cc-main .cm__btn[data-role=all]", "backgroundColor")
    assert_nil consent
  end

  test "Accept cookies keeps every category, hides the bar, and it stays hidden on the next page" do
    visit "/help"
    within(BAR) { click_button "Accept cookies" }

    assert_no_selector BAR
    assert_equal %w[advertising necessary personalisation], consent["categories"].sort
    visit "/about"
    assert_no_selector BAR
  end

  test "Cookie preferences opens the panel at the side with every category expanded, and saving keeps the choice" do
    visit "/help"
    within(BAR) { click_button "Cookie preferences" }

    assert_selector PANEL
    within(PANEL) do
      assert_selector ".pm__title", text: "Cookie preferences"
      assert_text "Functional cookies"
      assert_text "Advertising"
      assert_text "Personalisation"
      # as the University's tag: each category opens expanded
      assert_no_selector "button[aria-expanded=false]"
      assert_selector "input[type=checkbox][value=necessary][disabled]:checked", visible: :all
      find("input[type=checkbox][value=advertising]", visible: :all).click
      click_button "Save preferences"
    end

    assert_no_selector PANEL
    assert_no_selector BAR
    assert_equal %w[necessary personalisation], consent["categories"].sort
  end

  test "the bar stays on screen when the visitor moves to another page before answering" do
    visit "/help"
    assert_selector BAR
    within(".site-header") { click_link "About" }

    assert_current_path "/about"
    assert_selector BAR
  end

  test "on a phone the buttons stack full width with Cookie preferences above Accept cookies, as on unimelb.edu.au" do
    page.current_window.resize_to(390, 844)
    visit "/help"
    assert_selector BAR

    accept, prefs = %w[all show].map { |role| page.evaluate_script("(() => { const r = document.querySelector('#cc-main .cm__btn[data-role=#{role}]').getBoundingClientRect(); return [r.top, r.width] })()") }
    assert_operator prefs[0], :<, accept[0], "Cookie preferences should be above Accept cookies"
    assert_equal accept[1], prefs[1]
    scroll, client = page.evaluate_script("[document.documentElement.scrollWidth, document.documentElement.clientWidth]")
    assert_operator scroll, :<=, client
  end

  test "the page with the bar has no axe violations" do
    visit "/help"
    assert_selector BAR
    assert_accessible
  end
end
