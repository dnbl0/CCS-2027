require "application_system_test_case"

# Recent searches in the search box's suggestion list (CCS-206): focusing the empty box opens them; a keyboard user can move through,
# choose or dismiss them.
class RecentSearchesAutocompleteTest < ApplicationSystemTestCase
  setup do
    page.driver.set_cookie("country_acknowledged", "1")
    %w[skull violin].each do |term|
      visit search_catalog_path(q: term)
      assert_selector ".search-banner"
    end
  end

  def box = find(".search-banner input.search-q")

  test "focusing the empty box opens the recent searches in its list" do
    visit root_path
    find(".ccs-hero__search input.search-q").click

    assert_selector "#autocomplete-popup .search-suggestions__heading", text: /recent searches/i, visible: :visible
    assert_selector "#autocomplete-popup a[role=option]", text: /violin/
    assert_selector "#autocomplete-popup a[role=option]", text: "All recent searches"
  end

  test "the arrow keys and Enter choose a recent search" do
    visit root_path
    find(".ccs-hero__search input.search-q").click
    assert_selector "#autocomplete-popup a[role=option]", text: /skull/
    page.driver.browser.keyboard.type(:down)
    page.driver.browser.keyboard.type(:down)
    page.driver.browser.keyboard.type(:enter)

    assert_selector ".search-banner", text: /skull|violin/i
  end

  test "clicking a recent search runs it" do
    visit root_path
    find(".ccs-hero__search input.search-q").click
    find("#autocomplete-popup a[role=option]", text: /skull/).click

    assert_selector ".search-banner", text: /skull/i
  end

  test "Escape closes the list and leaves focus in the box" do
    visit root_path
    box = find(".ccs-hero__search input.search-q")
    box.click
    assert_selector "#autocomplete-popup a[role=option]", visible: :visible
    page.driver.browser.keyboard.type(:escape)

    assert_no_selector "#autocomplete-popup a[role=option]", visible: :visible
    assert_equal "q", page.evaluate_script("document.activeElement.name")
  end

  test "a visitor who has not searched sees no list" do
    page.driver.clear_cookies
    page.driver.set_cookie("country_acknowledged", "1")
    visit root_path
    find(".ccs-hero__search input.search-q").click

    assert_no_selector "#autocomplete-popup a[role=option]", visible: :visible
  end

  test "the sticky strip's box lists them too, inside the window" do
    visit root_path
    sleep 1
    page.execute_script("window.scrollTo(0, 1200)")
    assert_selector ".sticky-search.is-visible"
    find("#sticky_q").click

    assert_selector "#sticky-autocomplete-popup a[role=option]", text: /violin/, visible: :visible
    box = find("#sticky-autocomplete-popup").evaluate_script("(function(r){ return [r.left, r.right] })(this.getBoundingClientRect())")
    assert_operator box.first, :>=, 0
    assert_operator box.last, :<=, page.evaluate_script("window.innerWidth")
  end

  test "on a phone the list fits the window and the page does not scroll sideways" do
    page.driver.resize(390, 900)
    visit root_path
    find(".ccs-hero__search input.search-q").click

    assert_selector "#autocomplete-popup a[role=option]", visible: :visible
    assert page.evaluate_script("document.documentElement.scrollWidth <= window.innerWidth"), "the page scrolls sideways"
  ensure
    page.driver.resize(1440, 900)
  end

  test "the home page has no axe violations with the list open" do
    visit root_path
    find(".ccs-hero__search input.search-q").click
    assert_selector "#autocomplete-popup a[role=option]", visible: :visible

    assert_accessible
  end

  def rect(selector, root = page) = root.evaluate_script("(function(r){ return {left: r.left, right: r.right, top: r.top, bottom: r.bottom, height: r.height} })(document.querySelector(#{selector.to_json}).getBoundingClientRect())").transform_keys(&:to_sym)

  test "on a wide screen the list is as wide as the whole bar and starts at its left edge" do
    visit root_path
    find(".ccs-hero__search input.search-q").click
    assert_selector "#autocomplete-popup a[role=option]", visible: :visible

    bar = rect(".ccs-hero__search .input-group")
    list = rect("#autocomplete-popup")
    assert_in_delta bar[:left], list[:left], 2
    assert_in_delta bar[:right], list[:right], 2
    assert_operator list[:top], :>, bar[:bottom], "the list overlaps the bar"
  end

  test "every row is at least 44px tall, and a long term never pushes its day onto another line" do
    visit search_catalog_path(q: "The Savings Bank of South Australia - Depositor's Passbook, Clara Aldridge and more besides to make it long")
    assert_selector ".search-banner"
    visit root_path
    find(".ccs-hero__search input.search-q").click
    assert_selector "#autocomplete-popup a[role=option]", visible: :visible

    heights = page.all("#autocomplete-popup a[role=option]").map { |row| row.evaluate_script("this.getBoundingClientRect().height") }
    assert heights.all? { |height| height >= 43.5 }, "a row is under 44px: #{heights}"
    row = page.all("#autocomplete-popup a.search-suggestion--recent").first
    value = row.find(".search-suggestion__value").evaluate_script("(function(r){ return [r.top, r.bottom] })(this.getBoundingClientRect())")
    kind = row.find(".search-suggestion__kind").evaluate_script("(function(r){ return [r.top, r.bottom] })(this.getBoundingClientRect())")
    assert_operator kind.first, :>=, value.first - 1
    assert_operator kind.last, :<=, value.last + 1, "the day sits below its search term"
  end

  test "the pointer and the keyboard mark different rows differently" do
    visit root_path
    box = find(".ccs-hero__search input.search-q")
    box.click
    assert_selector "#autocomplete-popup a[role=option]", visible: :visible
    box.send_keys(:down)

    selected = find("#autocomplete-popup a[role=option][aria-selected=true]")
    assert_not_equal "none", selected.evaluate_script("getComputedStyle(this).outlineStyle"), "the keyboard's row has no outline"
  end

  test "the list is never taller than the window allows, and scrolls inside itself" do
    visit root_path
    find(".ccs-hero__search input.search-q").click
    assert_selector "#autocomplete-popup a[role=option]", visible: :visible

    assert_equal "auto", find("#autocomplete-popup").evaluate_script("getComputedStyle(this).overflowY")
    assert_operator find("#autocomplete-popup").evaluate_script("parseFloat(getComputedStyle(this).maxHeight)"), :<=, 26 * 16
  end
end
