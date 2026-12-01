require "test_helper"

# CCS-149: characterisation tests for SearchService, which adds two behaviours to Blacklight's search (the spelling retry and, under a few
# results, the count of what each filter hides). They read the real index, so they skip when no Solr answers (needs_solr).
class SearchServiceTest < ActionDispatch::IntegrationTest
  setup { needs_solr }

  test "a misspelt search that finds nothing is run again with Solr's correction, and the page says so" do
    get "/catalog", params: { q: "anatommy", search_field: "all_fields", any_assets: "1" }

    assert_response :success
    assert_select ".spelling-correction", /No results for\s+anatommy/
    assert_select ".spelling-correction", /Showing results for\s+anatomy/
    assert_select "#documents .document, #documents article", minimum: 1
  end

  test "a correctly spelt search is left alone" do
    get "/catalog", params: { q: "anatomy", search_field: "all_fields", any_assets: "1" }

    assert_response :success
    assert_select ".spelling-correction", count: 0
  end

  test "a search that finds nothing because of its filters makes no extra request and shows the filters as pills" do
    get "/catalog", params: { q: "microscope", search_field: "all_fields", any_assets: "1", f: { collection_ssim: [ "Grainger Museum Collection" ] } }

    assert_response :success
    assert_select ".no-results__filters .filter-collection_ssim"
    assert_select ".no-results", text: /\d/, count: 0 # no counts on the page
  end

  test "a search that finds nothing at all has no Filters row" do
    get "/catalog", params: { q: "zzzqxvjkw", search_field: "all_fields", any_assets: "1" }

    assert_response :success
    assert_select ".no-results__filters", count: 0
    assert_select ".no-results__hint", I18n.t("blacklight.search.zero_results.hint")
  end
end
