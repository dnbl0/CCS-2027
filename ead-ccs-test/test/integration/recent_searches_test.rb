require "test_helper"

# CCS-206: the last few search terms are offered where people search (a "Recent searches" button beside Advanced search in the
# home hero, the search banner and the sticky strip), so a past term can be run again without opening the Search History page.
class RecentSearchesTest < ActionDispatch::IntegrationTest
  test "a visitor who has not searched is offered nothing" do
    get "/"

    assert_response :success
    assert_select ".recent-searches", count: 0
  end

  test "after searching, each bar offers the recent terms, newest first, as links that run the search again" do
    get "/catalog", params: { q: "skull" }
    get "/catalog", params: { q: "violin" }

    get "/"

    assert_select ".ccs-hero__search .recent-searches", count: 1
    assert_select ".sticky-search .recent-searches", count: 1
    assert_select ".ccs-hero__search .recent-searches__list li:first-child .recent-searches__term", text: "violin"
    assert_select ".ccs-hero__search .recent-searches__link[href*='q=skull']", count: 1
    assert_select ".ccs-hero__search .recent-searches__when", text: "Today", minimum: 1
    assert_select ".ccs-hero__search .recent-searches__all[href$='/search-history']", text: "All recent searches"
  end

  test "it is a disclosure: a button linked to its list, closed to start with, and the two bars' ids differ" do
    get "/catalog", params: { q: "skull" }
    get "/"

    assert_select ".recent-searches button[aria-expanded=false][aria-controls]", count: 2
    assert_select ".recent-searches__panel[hidden]", count: 2
    ids = css_select(".recent-searches__panel").map { |panel| panel["id"] }
    assert_equal ids.uniq, ids
    assert_select ".recent-searches__panel[aria-labelledby]", count: 2
  end

  test "it follows Blacklight's own search history: Blacklight's Clear action empties it" do
    get "/catalog", params: { q: "skull" }
    get "/"
    assert_select ".recent-searches", minimum: 1

    delete "/search_history/clear" # Blacklight's route, the same Clear Search History button the history page has
    get "/"

    assert_select ".recent-searches", count: 0
  end

  test "a term is offered once, and at most five terms" do
    %w[a1 b2 c3 d4 e5 f6 a1].each { |term| get "/catalog", params: { q: term } }

    get "/"

    assert_select ".ccs-hero__search .recent-searches__link", count: 5
  end
end
