# frozen_string_literal: true

require "test_helper"

# Related records on a record page come from Solr's More Like This, read by Blacklight (SolrDocument#more_like_this). Solr's MLT
# component does not apply the request's filter queries to its matches, so a removed record (CCS-112) is left out here instead.
# Only records with a picture the visitor may see are offered (Dean, 7 Dec 2026).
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

  # Each match has a picture unless it is named in without_pictures; extra fields go on every match
  def document_with_matches(ids, without_pictures: [], **extra)
    docs = ids.map do |id|
      { "id" => id, "title_tsim" => [ "Title #{id}" ] }.merge(without_pictures.include?(id) ? {} : { "thumbnail_path_ssi" => "/media/#{id}.jpg" })
    end
    docs = docs.map { |doc| doc.merge(extra.transform_keys(&:to_s)) }
    body = { "response" => { "numFound" => 1, "start" => 0, "docs" => [ { "id" => "rec-1" } ] },
             "moreLikeThis" => { "rec-1" => { "numFound" => ids.size, "start" => 0, "docs" => docs } } }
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

  test "a match without a picture is never offered, and the next match with one takes its place" do
    assert_equal %w[a c e f], document_with_matches(%w[a b c d e f g], without_pictures: %w[b d]).more_like_this.map(&:id)
  end

  test "a picture the visitor may not see does not count: a restricted or culturally sensitive match is left out" do
    assert_empty document_with_matches(%w[a b], access_condition_ssi: "Community Restricted").more_like_this
    assert_empty document_with_matches(%w[a b], restrictions_tsi: "Culturally sensitive images").more_like_this
  end

  test "Solr is asked for enough matches to find four with pictures" do
    count = CatalogController.blacklight_config.default_document_solr_params[:"mlt.count"]
    assert_operator count, :>=, SolrDocument::RELATED_LIMIT * 5
  end

  test "no related records when Solr sent none" do
    assert_empty document_with_matches([]).more_like_this

    response = Blacklight::Solr::Response.new({ "response" => { "docs" => [ { "id" => "rec-1" } ] } }, {}, blacklight_config: CatalogController.blacklight_config)
    assert_empty response.documents.first.more_like_this
  end
end
