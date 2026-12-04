# frozen_string_literal: true

require "test_helper"

# The record page lists up to four Related records in their own section, as the search results' cards: Blacklight's More Like This,
# from Solr (Dean, 4 Dec 2026). It has no "Recently viewed" or "Similar objects" sections (removed on 3 Dec 2026: no approved Jira
# ticket). These need the Solr core, so they skip where there is none (the "rails" CI job).
class RecordRelatedTest < ActionDispatch::IntegrationTest
  setup do
    @cache = Rails.cache
    Rails.cache = ActiveSupport::Cache::MemoryStore.new
    needs_solr # after the cache is saved: a skip still runs the teardown
  end

  teardown { Rails.cache = @cache }

  def records_of_one_type
    response = Blacklight.default_index.connection.get("select", params: { q: "object_type_ssim:*", fl: "id,object_type_ssim", rows: 400 })
    response.dig("response", "docs").group_by { |doc| doc["object_type_ssim"].first }.values.find { |docs| docs.size >= 3 }
  end

  def path_for(doc) = "/catalog/#{ERB::Util.url_encode(doc['id'])}"

  test "a record page lists up to four related records, never the record itself" do
    first, = records_of_one_type

    get path_for(first)

    assert_response :success
    assert_select "section.record-related #related-records-heading", text: "Related records"
    links = css_select(".record-related .result-card .document-title-heading a")
    assert_includes 1..4, links.size
    assert(links.none? { |link| link["href"].end_with?(path_for(first)) }, "the record is not related to itself")
    assert_select ".record-main__side .record-related", count: 0, message: "its own section, not in the side column"
  end

  test "a related record the visitor saved says Saved on its card, and the others say Save" do
    first, = records_of_one_type
    get path_for(first)
    saved_id = css_select(".record-related .result-card").first["data-document-id"]
    saved = css_select(".record-related .result-card .document-title-heading a").first["href"].split("/").last
    put "/bookmarks/#{saved}", xhr: true, headers: { "Accept" => "application/json" }
    assert_response :success

    get path_for(first)

    assert_select ".record-related .result-card[data-document-id='#{saved_id}'] .toggle-bookmark-label.checked", text: /Saved/
    assert_select ".record-related .result-card:not([data-document-id='#{saved_id}']) .toggle-bookmark-label.checked", count: 0
  end

  test "a record page has no Similar objects frame, and no Recently viewed section" do
    first, second = records_of_one_type

    get path_for(first)
    get path_for(second)

    assert_response :success
    assert_select "turbo-frame#similar-records", count: 0
    assert_select "section#recently-viewed", count: 0
  end

  test "reloading a record does not list it beside itself" do
    first, = records_of_one_type

    2.times { get path_for(first) }

    assert_select "section#recently-viewed", count: 0
  end

  test "My data holds no recently viewed list, and the record pages still show none after Delete my data" do
    first, second = records_of_one_type
    get path_for(first)
    get path_for(second)

    get "/my-data"
    assert_no_match(/recently viewed/, response.body)

    delete "/my-data"
    get path_for(second)
    assert_select "section#recently-viewed", count: 0
  end

  test "the lists are for this visitor only: a page is not shared between visitors" do
    first, second = records_of_one_type
    get path_for(first)
    get path_for(second)

    assert_no_match(/public/, response.headers["Cache-Control"].to_s)
    open_session do |other|
      other.get path_for(second)
      other.assert_select "section#recently-viewed", count: 0
    end
  end
end
