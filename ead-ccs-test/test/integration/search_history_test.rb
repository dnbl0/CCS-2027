require "test_helper"

# CCS-143 uses Blacklight's own search history (searches saved in the session, the /search-history page with its
# recent-searches list and Clear history button). CCS-206 groups it by day (Today, Yesterday, 2 days ago ...) and offers
# "Search again": a new term, or one of the last few: app/views/search_history/index.html.erb.
class SearchHistoryTest < ActionDispatch::IntegrationTest
  test "searches are saved and listed on Blacklight's own history page, newest first" do
    get "/catalog", params: { q: "skull" }
    get "/catalog", params: { q: "violin" }

    get "/search-history"

    assert_response :success
    assert_select ".page-banner h1, h1", text: "Search history"
    assert_select "ul.search-history .query a", count: 2
    assert_select "ul.search-history li:first-child .query", text: /violin/
    assert_select "a[data-turbo-method=delete]", text: "Clear Search History"
    assert_select ".breadcrumb-strip", text: /Search history/
    assert_select ".search-history-day h3", count: 1, text: "Today"
  end

  test "searches from earlier days are listed under their own day, newest day first" do
    get "/catalog", params: { q: "skull" }
    Search.update_all(created_at: 2.days.ago)
    get "/catalog", params: { q: "violin" }

    get "/search-history"

    assert_select ".search-history-day h3", count: 2
    assert_select ".search-history-day:first-of-type h3", text: "Today"
    assert_select ".search-history-day:first-of-type .query", text: /violin/
    assert_select ".search-history-day:last-of-type .query", text: /skull/
    assert_select ".search-history-day:last-of-type h3", text: "2 days ago"
    assert_select ".search-history-day:last-of-type time[datetime]", text: /\w+ \d+ \w+/
  end

  test "the filters are applied-filter pills in their own column, with the filter's name for screen readers" do
    get "/catalog", params: { q: "skull" }
    follow_redirect! # the default "With a digital asset" filter (SearchDefaults)

    get "/search-history"

    assert_select ".filters .applied-filter .filter-value", text: "With a digital asset"
    assert_select ".filters .applied-filter .filter-name", text: /With Digital Asset/
    assert_select ".filters .applied-filter .remove", count: 0
    assert_select ".search-history-day__meta", text: /1 search/
  end

  test "Search again offers a new search and the last few terms, newest first" do
    %w[skull violin].each { |term| get "/catalog", params: { q: term } }

    get "/search-history"

    assert_select "form[role=search][action='/catalog'] input[type=search][name=q]"
    assert_select "label[for=history-new-search]", text: "Start a new search"
    assert_select ".history-recent .history-chip", count: 2
    assert_select ".history-recent li:first-child .history-chip", text: "violin"
    assert_select ".history-recent .history-chip[href*='q=violin']"
  end

  test "each search shows when it was made" do
    get "/catalog", params: { q: "skull" }

    get "/search-history"

    assert_select ".search-history-item time[datetime]", count: 1
  end

  test "a visitor with no searches is told so" do
    get "/search-history"

    assert_select ".saved-empty__text", text: /no search history/i
    assert_select ".search-history-day", count: 0
    assert_select ".history-again", count: 0
  end
end
