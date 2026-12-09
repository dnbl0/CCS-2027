require "test_helper"

# CCS-206: an empty search box lists the visitor's recent searches in its suggestion list (the <auto-complete> element's popup, with
# fetch-on-empty). They come from Blacklight's own search history (searches_from_history); typing replaces them with the usual suggestions.
class RecentSearchesSuggestTest < ActionDispatch::IntegrationTest
  test "every search bar's <auto-complete> fetches on focus, even when the box is empty" do
    get "/"

    assert_select "auto-complete[fetch-on-empty]", minimum: 2 # the hero's and the sticky strip's
    assert_select ".recent-searches", count: 0 # the old button under the bar is gone
  end

  test "an empty query lists the recent terms, newest first, as options that are links to their searches" do
    %w[skull violin].each { |term| get "/catalog", params: { q: term } }

    get "/catalog/suggest", params: { q: "" }

    assert_response :success
    assert_select "li.search-suggestions__heading[aria-hidden=true]", text: "Recent searches"
    assert_select "li[role=presentation] > a[role=option].search-suggestion", minimum: 3
    assert_select "a[role=option] .search-suggestion__value", text: "violin"
    assert_select "a[role=option][href*='q=skull']"
    assert_select "a[role=option]:first-of-type .search-suggestion__value", text: "violin"
    assert_select "a[role=option] .search-suggestion__kind", text: "Today", minimum: 2
    assert_select "a[role=option] .visually-hidden", text: /Recent search:/, minimum: 2
    assert_select ".search-suggestions__all a[role=option][href$='/search-history']", text: "All recent searches"
  end

  test "a recent search in a field other than All Fields says which, and every recent search has a decorative clock" do
    get "/catalog", params: { q: "flute", search_field: "title" }
    get "/catalog", params: { q: "skull" }

    get "/catalog/suggest", params: { q: "" }

    assert_select "a[role=option].search-suggestion--recent svg.search-suggestion__icon[aria-hidden=true]", count: 2
    assert_select "a[role=option] .search-suggestion__kind", text: /\ATitle · Today\z/
    assert_select "a[role=option] .search-suggestion__kind", text: "Today"
    assert_select ".search-suggestions__all a[role=option] svg[aria-hidden=true]", count: 1
  end

  test "a term is listed once, and at most five terms" do
    %w[a1 b2 c3 d4 e5 f6 a1].each { |term| get "/catalog", params: { q: term } }

    get "/catalog/suggest", params: { q: "  " }

    assert_select "a[role=option].search-suggestion--recent .search-suggestion__value", count: 5
  end

  test "a visitor with no searches gets an empty list" do
    get "/catalog/suggest", params: { q: "" }

    assert_response :success
    assert_select "li", count: 0
  end

  test "it follows Blacklight's own search history: Blacklight's Clear action empties the list" do
    get "/catalog", params: { q: "skull" }
    get "/catalog/suggest", params: { q: "" }
    assert_select "a[role=option]", minimum: 1

    delete "/search_history/clear"
    get "/catalog/suggest", params: { q: "" }

    assert_select "li", count: 0
  end
end
