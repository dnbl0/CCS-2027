# frozen_string_literal: true

require "test_helper"

# Related records on a record page come from Solr's More Like This, read by Blacklight (SolrDocument#more_like_this). Solr's MLT
# component does not apply the request's filter queries to its matches, so a removed record (CCS-112) is left out here instead.
class SolrDocumentMoreLikeThisTest < ActiveSupport::TestCase
  setup do
    @cache = Rails.cache
    Rails.cache = ActiveSupport::Cache::MemoryStore.new
    SuppressedRecord.forget!
  end

  teardown do
    Rails.cache = @cache
    SuppressedRecord.forget!
  end

  def document_with_matches(ids)
    body = { "response" => { "numFound" => 1, "start" => 0, "docs" => [ { "id" => "rec-1" } ] },
             "moreLikeThis" => { "rec-1" => { "numFound" => ids.size, "start" => 0, "docs" => ids.map { |id| { "id" => id, "title_tsim" => [ "Title #{id}" ] } } } } }
    response = Blacklight::Solr::Response.new(body, {}, blacklight_config: CatalogController.blacklight_config)
    response.documents.first
  end

  test "up to four related records, in Solr's order" do
    related = document_with_matches(%w[a b c d e f]).more_like_this

    assert_equal %w[a b c d], related.map(&:id)
    assert(related.all?(SolrDocument))
  end

  test "a removed record is never offered, and the next match takes its place" do
    SuppressedRecord.suppress!("b", reason: "Removed (test)", by: "Test")
    SuppressedRecord.forget!

    assert_equal %w[a c d e], document_with_matches(%w[a b c d e f]).more_like_this.map(&:id)
  end

  test "no related records when Solr sent none" do
    assert_empty document_with_matches([]).more_like_this

    response = Blacklight::Solr::Response.new({ "response" => { "docs" => [ { "id" => "rec-1" } ] } }, {}, blacklight_config: CatalogController.blacklight_config)
    assert_empty response.documents.first.more_like_this
  end
end
