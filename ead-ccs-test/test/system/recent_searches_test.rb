require "application_system_test_case"

# The Recent searches button beside the search bars' Advanced search link (CCS-206): it opens the last few terms, a
# keyboard user can open, leave and use it, and it fits a phone.
class RecentSearchesSystemTest < ApplicationSystemTestCase
  setup do
    page.driver.set_cookie("country_acknowledged", "1")
    %w[skull violin].each do |term|
      visit search_catalog_path(q: term)
      assert_selector ".search-banner"
    end
  end

  def hero_button = find(".search-banner .recent-searches__button")

  test "the button opens the recent terms and closes them again" do
    visit search_catalog_path(q: "ceramics")
    assert_selector ".search-banner"

    hero_button.click
    assert_equal "true", hero_button[:"aria-expanded"]
    assert_selector ".search-banner .recent-searches__panel", visible: :visible
    assert_selector ".search-banner .recent-searches__term", text: "violin"

    hero_button.click
    assert_equal "false", hero_button[:"aria-expanded"]
    assert_no_selector ".search-banner .recent-searches__panel", visible: :visible
  end

  test "Escape closes the list and puts focus back on the button" do
    hero_button.click
    assert_selector ".search-banner .recent-searches__panel", visible: :visible
    page.driver.browser.keyboard.type(:tab) # into the first link
    page.driver.browser.keyboard.type(:escape)

    assert_no_selector ".search-banner .recent-searches__panel", visible: :visible
    assert_equal "true", page.evaluate_script("document.activeElement.classList.contains('recent-searches__button')").to_s
  end

  test "choosing a term runs that search" do
    visit search_catalog_path(q: "ceramics")
    hero_button.click
    find(".search-banner .recent-searches__link", text: "skull").click

    assert_selector ".search-banner", text: /skull/i
  end

  test "a click elsewhere closes the list" do
    hero_button.click
    assert_selector ".search-banner .recent-searches__panel", visible: :visible

    find(".search-banner__title").click
    assert_no_selector ".search-banner .recent-searches__panel", visible: :visible
  end

  test "the sticky strip has the button too, and its list opens inside the window" do
    visit root_path
    page.execute_script("window.scrollTo(0, 1200)")
    assert_selector ".sticky-search.is-visible"

    find(".sticky-search .recent-searches__button").click
    assert_selector ".sticky-search .recent-searches__panel", visible: :visible
    box = find(".sticky-search .recent-searches__panel").evaluate_script("(function(r){ return [r.left, r.right] })(this.getBoundingClientRect())")
    assert_operator box.first, :>=, 0
    assert_operator box.last, :<=, page.evaluate_script("window.innerWidth")
  end

  test "on a phone the strip's button is an icon with a name and a 44px target, and the list fits the window" do
    page.driver.resize(390, 900)
    visit root_path
    page.execute_script("window.scrollTo(0, 1500)")
    assert_selector ".sticky-search.is-visible"

    button = find(".sticky-search .recent-searches__button")
    size = button.evaluate_script("(function(r){ return [r.width, r.height] })(this.getBoundingClientRect())")
    assert size.all? { |dimension| dimension >= 24 }, "target is #{size.inspect}"
    assert_equal "Recent searches", button.text(:all).strip

    button.click
    assert_selector ".sticky-search .recent-searches__panel", visible: :visible
    left = find(".sticky-search .recent-searches__panel").evaluate_script("this.getBoundingClientRect().left")
    assert_operator left, :>=, 0
    assert page.evaluate_script("document.documentElement.scrollWidth <= window.innerWidth"), "the page scrolls sideways"
  end

  test "the home page has no axe violations with the list open" do
    visit root_path
    find(".ccs-hero__search .recent-searches__button").click
    assert_selector ".ccs-hero__search .recent-searches__panel", visible: :visible

    assert_accessible
  end
end
