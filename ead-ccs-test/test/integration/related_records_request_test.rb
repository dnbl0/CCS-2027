# frozen_string_literal: true

require "test_helper"
require_relative "../support/solr_requests"

# Only the record page asks Solr for More Like This (the Related records, Blacklight's MoreLikeThisComponent). Its one request goes
# to the search handler (Solr's real-time get handler has no MLT) and looks the record up by id. Solr is not needed: the requests are
# captured below the app (SolrRequests) and answered empty.
class RelatedRecordsRequestTest < ActionDispatch::IntegrationTest
  include SolrRequests

  def record_request(sent) = sent.find { |request| request.params["id"] == "emu-other-1" }

  test "the record page's request asks for four related records, plus room for any removed ones" do
    request = record_request(capture_solr { get "/catalog/emu-other-1" })

    assert request, "the record page asked Solr for the record"
    assert_equal "select", request.path.delete_prefix("/")
    assert_equal "{!term f=id v=$id}", request.params["q"]
    assert_equal "lucene", request.params["defType"], "edismax would read the term query as words"
    assert_equal "true", request.params["mlt"]
    assert_operator request.params["mlt.count"].to_i, :>, 4
    assert_equal "false", request.params["facet"]
    assert_equal "false", request.params["spellcheck"]
  end

  test "a search does not ask for related records" do
    sent = capture_solr do
      get "/catalog?q=lyre"
      follow_redirect! while response.redirect?
    end

    assert_not_empty sent
    assert(sent.none? { |request| request.params["mlt"] == "true" })
  end
end
