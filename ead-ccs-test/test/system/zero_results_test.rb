require "application_system_test_case"

# A search that found nothing, against the Solr core at SOLR_URL, after the static site's no-results page (Figma
# "section/no-results"): the light search band, no sidebar, a Filters row of pills, the Jira wording, a hint and what to try.
# The word is one no record holds, so the page is empty in any index; the filters are still listed.
class ZeroResultsTest < ApplicationSystemTestCase
  NOMATCH = "zzzqxqxnomatch"

  setup do
    page.driver.set_cookie("country_acknowledged", "1")
  end

  test "zero results with the default filter: the filter is a pill, there are no counts, and the page has no axe violations" do
    visit search_catalog_path(q: NOMATCH, search_field: "all_fields", f: { has_digital_asset: [ "with" ] })

    assert_selector ".search-banner--no-results"
    assert_no_selector "#sidebar"
    within(".no-results") do
      assert_selector ".no-results__filters-label", text: /filters/i
      assert_selector ".no-results__filters .filter-has_digital_asset"
      assert_selector ".no-results__title", exact_text: I18n.t("blacklight.search.zero_results.title")
      assert_selector ".no-results__hint", exact_text: I18n.t("blacklight.search.zero_results.hint_filtered")
      assert_selector ".no-results__list li", count: 3
      assert_no_text(/\d/)
    end
    assert_accessible
  end

  test "a whole collection with no records here yet: the page names it, offers its University page, and has no axe violations" do
    visit search_catalog_path(any_assets: "1", search_field: "all_fields", f: { collection_ssim: [ "Visual Cultures Resource Centre" ] })

    within(".no-results") do
      assert_selector ".no-results__filters .filter-collection_ssim"
      assert_selector ".no-results__title", exact_text: "Records from the Visual Cultures Resource Centre are not in Collections Navigator yet."
      assert_selector ".no-results__hint a[href^='https://arts.unimelb.edu.au/']", text: "Visual Cultures Resource Centre on the University of Melbourne website"
      assert_no_selector ".no-results__try"
    end
    assert_accessible
  end

  test "taking a pill off keeps the search and the search field, and removes only that filter" do
    visit search_catalog_path(q: NOMATCH, search_field: "all_fields",
                              f: { has_digital_asset: [ "with" ], collection_ssim: [ "Grainger Museum" ] })

    query = Rack::Utils.parse_nested_query(URI(find(".no-results__filters .filter-collection_ssim a.remove")[:href]).query)
    assert_equal NOMATCH, query["q"]
    assert_equal "all_fields", query["search_field"]
    assert_equal [ "with" ], query.dig("f", "has_digital_asset")
    assert_nil query.dig("f", "collection_ssim")
  end
end
