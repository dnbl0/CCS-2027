require "application_system_test_case"

# The "With a digital asset" switch in a browser: Space turns it off and on, focus comes back to it after the page reloads,
# and the results page has no axe violations either way. Every record is searched, so the page has results in any index.
class DigitalAssetSwitchSystemTest < ApplicationSystemTestCase
  setup { page.driver.set_cookie("country_acknowledged", "1") }

  # Focus is put back once the page has loaded: give it a moment
  def focused_switch?
    5.times do
      return true if page.evaluate_script("document.activeElement?.id") == "digital-asset-switch"

      sleep 0.2
    end
    false
  end

  test "Space turns it on and off, focus stays on it, and the page has no axe violations" do
    visit search_catalog_path(q: "", search_field: "all_fields", any_assets: "1")
    assert_selector "#digital-asset-switch[aria-checked=false]"
    assert_accessible

    find("#digital-asset-switch").send_keys(:space)
    assert_current_path(/has_digital_asset/)
    # Wait for the new page: the switch on, or (an index with no digital assets, CI's) the empty page's pill. The old page's
    # switch can still be there for a moment after the address changes.
    on = "#digital-asset-switch[aria-checked=true]"
    assert_selector "#{on}, .no-results__filters .filter-has_digital_asset"
    if page.has_selector?(on, wait: 0)
      assert focused_switch?, "focus is back on the switch after the page reloads"
      find("#digital-asset-switch").send_keys(:space)
    else
      # An index with no record that has a digital asset (CI's): the empty page has no toolbar, and its pill turns it off
      within(".no-results__filters") { find(".filter-has_digital_asset a.remove").click }
    end

    assert_selector "#digital-asset-switch[aria-checked=false]"
    assert_current_path(/any_assets=1/)
    assert_accessible
  end

  test "focus comes back to the switch after the page reloads" do
    visit search_catalog_path(q: "", search_field: "all_fields", any_assets: "1")
    page.execute_script("sessionStorage.setItem('ccs.return-focus', 'digital-asset-switch')") # as pressing it does
    visit search_catalog_path(q: "", search_field: "all_fields", any_assets: "1")

    assert focused_switch?, "focus is on the switch"
    assert_not page.evaluate_script("sessionStorage.getItem('ccs.return-focus')"), "only the next page is affected"
  end

  test "on a phone it has a row of its own, above sort, with nothing wider than the screen" do
    page.driver.resize(390, 844)
    visit search_catalog_path(q: "", search_field: "all_fields", any_assets: "1")

    switch_bottom = page.evaluate_script("document.querySelector('.asset-switch').getBoundingClientRect().bottom")
    sort_top = page.evaluate_script("document.querySelector('#sortAndPerPage .sort-dropdown').getBoundingClientRect().top")
    assert_operator switch_bottom, :<=, sort_top
    assert_equal 0, page.evaluate_script("document.documentElement.scrollWidth - document.documentElement.clientWidth")
  ensure
    page.driver.resize(1440, 900)
  end
end
