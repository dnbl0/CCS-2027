require "application_system_test_case"

# /discover in a real browser with axe (WCAG 2.2 AA), at desktop width and at 320px. (The record page's Similar objects were removed on
# 3 Dec 2026: no approved ticket.)
class DiscoverTest < ApplicationSystemTestCase
  setup { page.driver.set_cookie("country_acknowledged", "1") }
  teardown { page.current_window.resize_to(1440, 900) }

  [ [ "desktop", 1440 ], [ "320px", 320 ] ].each do |name, width|
    test "/discover has no axe violations and does not scroll sideways at #{name}" do
      page.current_window.resize_to(width, 900)
      visit "/browse/discover"

      assert_selector "h1", text: "Discover", count: 1
      assert_selector "h2", text: "Pick of the day"
      assert_selector ".discover-section--featured article", minimum: 2
      assert_accessible tags: AXE_TAGS + WCAG22_TAGS
      assert page.evaluate_script("document.documentElement.scrollWidth <= window.innerWidth"), "the page scrolls sideways"
    end
  end
end
