require "test_helper"

# CCS-143 uses Blacklight's own search history (searches saved in the session, the /search-history page with its
# recent-searches list and Clear history button). CCS-206 groups it by day (Today, Yesterday, 2 days ago ...): app/views/search_history/index.html.erb.
# Each row is the search's term alone, linked to the whole search (Dean, 9 Dec 2026): no filter pills, no "Search again" panel.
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

  test "a row is the search's term alone: no filter pills, and the link still opens the search with its filters" do
    get "/catalog", params: { q: "skull" }
    follow_redirect! # the default "With a digital asset" filter (SearchDefaults)

    get "/search-history"

    assert_select ".search-history-item .applied-filter", count: 0
    assert_select ".search-history-item .filters", count: 0
    assert_select ".search-history-item .query a[href*='has_digital_asset']", text: /skull/
    assert_select ".history-again", count: 0
  end

  test "each search shows when it was made" do
    get "/catalog", params: { q: "skull" }

    get "/search-history"

    assert_select ".search-history-item time[datetime]", count: 1
  end

  test "a day shows its latest five searches; the rest are behind a Show more disclosure, in the same order" do
    (1..7).each { |n| get "/catalog", params: { q: "term#{n}" } }

    get "/search-history"

    assert_select ".search-history-day", count: 1
    assert_select ".search-history-day__meta", text: /7 searches/ # the day's count is all of them
    assert_select ".search-history-day > ul.search-history-list .search-history-item", count: 5
    assert_select ".search-history-day > ul.search-history-list li:first-child .query", text: /term7/
    assert_select "details.search-history-more", count: 1
    assert_select "details.search-history-more summary .search-history-more__open", text: "Show 2 more searches"
    assert_select "details.search-history-more summary .search-history-more__close", text: "Show fewer searches"
    assert_select "details.search-history-more .search-history-item", count: 2
    assert_select "details.search-history-more li:first-child .query", text: /term2/
    assert_select "details.search-history-more .history-action", minimum: 2 # the hidden ones keep Save / Share / Delete
  end

  test "a day of five or fewer searches has no Show more" do
    (1..5).each { |n| get "/catalog", params: { q: "term#{n}" } }

    get "/search-history"

    assert_select ".search-history-item", count: 5
    assert_select "details.search-history-more", count: 0
  end

  test "each day has its own five" do
    (1..6).each { |n| get "/catalog", params: { q: "old#{n}" } }
    Search.update_all(created_at: 3.days.ago, updated_at: 3.days.ago)
    (1..6).each { |n| get "/catalog", params: { q: "new#{n}" } }

    get "/search-history"

    assert_select ".search-history-day", count: 2
    assert_select "details.search-history-more", count: 2
    assert_select ".search-history-day > ul.search-history-list .search-history-item", count: 10
  end

  test "a visitor with no searches is told so" do
    get "/search-history"

    assert_select ".saved-empty__text", text: /no search history/i
    assert_select ".search-history-day", count: 0
    assert_select ".history-again", count: 0
  end
end
