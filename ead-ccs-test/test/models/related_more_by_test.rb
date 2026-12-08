# frozen_string_literal: true

require "test_helper"

# The record page's way on from Related records (plan step 5, decision 27): "More by [maker]", the catalogue filtered to the record's
# maker. Only for a specific maker ("Unknown" is no maker) who has more records than this one, so the link never opens just the record
# the visitor is already on. count: how many records the index holds by a maker (the page asks Solr; the tests pass a lambda).
class RelatedMoreByTest < ActiveSupport::TestCase
  def doc(fields) = SolrDocument.new({ "id" => "x" }.merge(fields))

  def more_by(fields, counts) = RelatedRecords::MoreBy.for(doc(fields), count: ->(maker) { counts.fetch(maker, 0) })

  test "the record's maker, named as a person reads it, with the catalogue search filtered to them" do
    found = more_by({ "creator_ssim" => [ "Hall, Bernard" ] }, { "Hall, Bernard" => 24 })

    assert_equal "Bernard Hall", found.name
    assert_equal({ any_assets: "1", f: { "creator_ssim" => [ "Hall, Bernard" ] }, search_field: "all_fields" }, found.search_params)
  end

  test "a general maker is passed over for the next one" do
    found = more_by({ "creator_ssim" => [ "Unknown", "Young, Blamire" ] }, { "Unknown" => 900, "Young, Blamire" => 3 })

    assert_equal "Blamire Young", found.name
  end

  test "no link when the maker has no record but this one, or the record has no maker" do
    assert_nil more_by({ "creator_ssim" => [ "Hall, Bernard" ] }, { "Hall, Bernard" => 1 })
    assert_nil more_by({ "creator_ssim" => [ "Unknown" ] }, { "Unknown" => 900 })
    assert_nil more_by({}, {})
  end
end
