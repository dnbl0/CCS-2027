require "application_system_test_case"

# CCS-43 in a browser: the panel opens from the keyboard, keeps focus on its button, and has no axe violations. It comes under a
# search that finds a few records: a collection holding between one and nine of the records "skull" finds, filtered on.
class SearchDiagnosticsSystemTest < ApplicationSystemTestCase
  setup { page.driver.set_cookie("country_acknowledged", "1") }

  def collection_with_a_few
    response = Blacklight::Solr::Repository.new(CatalogController.blacklight_config)
                                           .search(params: { q: "skull", rows: 0, facet: true, "facet.field": "collection_ssim", "facet.limit": -1 })
    Array(response.dig("facet_counts", "facet_fields", "collection_ssim")).each_slice(2).find { |_, count| count.between?(1, 9) }&.first
  end

  test "the panel opens with Enter, focus stays on its button, and the page has no axe violations" do
    collection = collection_with_a_few
    skip "no collection holds a few of the records for skull in this index" unless collection

    visit search_catalog_path(q: "skull", search_field: "all_fields", any_assets: "1", f: { collection_ssim: [ collection ] })
    assert_selector "details.why-results:not([open])"
    page.execute_script("document.querySelector('.why-results__summary').focus()")
    page.driver.browser.keyboard.type(:Enter)

    assert_selector "details.why-results[open]"
    assert page.evaluate_script("document.activeElement.matches('.why-results__summary')")
    assert_selector ".why-results a", text: /Take off “Collection Title: #{Regexp.escape(collection)}”/
    assert_accessible
  end
end
