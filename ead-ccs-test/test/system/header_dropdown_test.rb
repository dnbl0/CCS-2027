require "application_system_test_case"

# The header's dropdown panels under the header (as on unimelb.edu.au; Search collections is the full-width mega menu), and the page below the header is dimmed while it is open; clicking the dimmed page closes it.
class HeaderDropdownTest < ApplicationSystemTestCase
  setup do
    page.driver.set_cookie("country_acknowledged", "1")
    page.current_window.resize_to(1400, 900)
  end

  test "the open Search collections panel is the University mega menu: full width beside the logo, the collections in four columns" do
    visit search_catalog_path(q: "print", search_field: "all_fields")
    find(".site-nav__trigger", text: "Search collections").click
    assert_selector "#site-nav-records", visible: :visible

    box = page.evaluate_script("(() => { const r = document.getElementById('site-nav-records').getBoundingClientRect(); const h = document.querySelector('.site-header').getBoundingClientRect(); const b = document.querySelector('.site-header__brand').getBoundingClientRect(); return { left: r.left, right: r.right, top: r.top, headerBottom: h.bottom, headerRight: h.right, brandRight: b.right } })()")
    assert_in_delta box["headerRight"], box["right"], 1, "the panel runs to the header's right edge"
    assert_in_delta box["brandRight"], box["left"], 2, "the panel starts beside the logo block"
    assert_in_delta box["headerBottom"], box["top"], 1, "the panel starts directly under the header"
    lefts = page.evaluate_script("[...document.querySelectorAll('#site-nav-records .site-nav__panel-list--columns > li')].map(li => Math.round(li.getBoundingClientRect().left))")
    assert_equal 4, lefts.uniq.size, "four columns"
    assert_equal lefts.sort, lefts, "filled top to bottom, column by column"
    assert_accessible(tags: AXE_TAGS + WCAG22_TAGS, within: "#site-nav-records")
  end

  test "the open Browse panel is the same mega menu: full width beside the logo, every collection in four columns" do
    cache = Rails.cache
    Rails.cache = ActiveSupport::Cache::MemoryStore.new
    rows = (1..13).map { |n| { "value" => "Collection #{format("%02d", n)}", "count" => 10, "image" => nil } }
    Rails.cache.write(SuppressedRecord.cache_key("categories/v1/collections"), rows, expires_in: 1.day)
    visit search_catalog_path(q: "print", search_field: "all_fields")
    find(".site-nav__trigger", text: "Browse").click
    assert_selector "#site-nav-browse", visible: :visible

    box = page.evaluate_script("(() => { const r = document.getElementById('site-nav-browse').getBoundingClientRect(); const h = document.querySelector('.site-header').getBoundingClientRect(); const b = document.querySelector('.site-header__brand').getBoundingClientRect(); return { left: r.left, right: r.right, headerRight: h.right, brandRight: b.right } })()")
    assert_in_delta box["headerRight"], box["right"], 1
    assert_in_delta box["brandRight"], box["left"], 2
    lefts = page.evaluate_script("[...document.querySelectorAll('#site-nav-browse .site-nav__panel-list--columns > li')].map(li => Math.round(li.getBoundingClientRect().left))")
    assert_equal 13, lefts.size # four rows: 4, 4, 4 and 1
    assert_equal 4, lefts.uniq.size, "four columns"
    assert_equal lefts.sort, lefts, "filled top to bottom, column by column"
    assert_accessible(tags: AXE_TAGS + WCAG22_TAGS, within: "#site-nav-browse")
  ensure
    Rails.cache = cache if cache
  end

  test "the page below the header is dimmed while a dropdown is open, and clicking it closes the dropdown" do
    visit root_path
    dim = "(() => { const s = getComputedStyle(document.querySelector('.site-header'), '::after'); return s.content === 'none' ? null : s.backgroundColor })()"
    assert_nil page.evaluate_script(dim)

    find(".site-nav__trigger", text: "Search collections").click
    assert_selector ".site-nav__trigger[aria-expanded=true]"
    assert_equal "rgba(0, 0, 0, 0.65)", page.evaluate_script(dim)

    page.driver.click(200, 880) # on the dimmed page, below the full-width panel
    assert_no_selector ".site-nav__trigger[aria-expanded=true]"
    assert_nil page.evaluate_script(dim)
  end

  test "Saved opens a panel with the visitor's own pages, and a link in it opens that page" do
    visit root_path
    find(".site-nav__trigger", text: "Saved").click
    assert_selector "#site-nav-saved", visible: :visible
    %w[Saved\ records Saved\ lists Saved\ searches Search\ history Compare\ images].each { |label| assert_selector "#site-nav-saved a", text: label }
    page.save_screenshot(Rails.root.join("tmp/screenshots/my_saved_items_desktop.png").to_s)

    within("#site-nav-saved") { click_link "Search history" }
    assert_current_path "/search-history"
    assert_selector "h1", text: "Search history"
  end

  test "Escape closes an open dropdown and returns focus to its trigger" do
    visit root_path
    trigger = find(".site-nav__trigger", text: "Help")
    trigger.click
    assert_selector "#site-nav-help", visible: :visible
    page.driver.browser.keyboard.type(:Escape)
    assert_no_selector ".site-nav__trigger[aria-expanded=true]"
    assert_equal "site-nav-help", page.evaluate_script("document.activeElement.getAttribute('aria-controls')")
  end

  test "on a phone, opening a section moves focus to its Back button, and Back returns it to the trigger" do
    page.current_window.resize_to(390, 800)
    visit root_path
    find(".site-header__menu").click
    find(".site-nav__trigger", text: "Help").click
    assert_selector "#site-nav-help", visible: :visible
    assert page.evaluate_script("document.activeElement.closest('#site-nav-help') !== null")

    find("#site-nav-help .site-nav__back").click
    assert_equal "site-nav-help", page.evaluate_script("document.activeElement.getAttribute('aria-controls')")
  end
end
