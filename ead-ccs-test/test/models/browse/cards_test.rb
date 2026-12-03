# frozen_string_literal: true

require "test_helper"
require_relative "../../support/discovery_records"
require_relative "../../support/outages"

class Browse::CardsTest < ActiveSupport::TestCase
  include DiscoveryRecords
  include Outages

  setup do
    @cache = Rails.cache
    Rails.cache = ActiveSupport::Cache::MemoryStore.new
  end

  teardown { Rails.cache = @cache }

  def hub(slug) = BrowseHubs.find(slug)

  # What the index answers: the values that have records with a thumbnail (facet), the records of a value (for its picture) and the
  # kinds and collections of a value's records (its description)
  def index(values:, records: {}, facet_queries: {})
    lambda do |params|
      params = params.to_h.with_indifferent_access
      if params[:"facet.query"]
        canned_response([]).tap { |body| body["facet_counts"]["facet_queries"] = facet_queries }
      elsif params[:"facet.field"].is_a?(Array)
        canned_response([]).tap do |body|
          body["facet_counts"]["facet_fields"] = { "classification_ssim" => [ "prints", 3, "drawings", 1 ], "collection_ssim" => [ "University Art Collection", 4 ] }
        end
      elsif params[:"facet.field"]
        canned_response([]).tap { |body| body["facet_counts"]["facet_fields"] = { params[:"facet.field"] => values.flatten } }
      else
        label = params[:fq].to_a.last.to_s[/"(.*)"/, 1]
        canned_response(records.fetch(label, []))
      end
    end
  end

  test "the wall: the values that have a picture, each opening its own page, with every record counted" do
    values = (1..3).map { |number| [ "Gift #{number}", 100 - number ] }
    records = values.to_h { |label, _count| [ label, [ view_only_record("r-#{label}") ] ] }

    cards = with_canned_search(index(values: values, records: records)) { |_seen| Browse::Cards.wall(hub("named-collections")) }

    assert_equal [ "Gift 1", "Gift 2", "Gift 3" ], cards.map(&:label)
    assert_equal({ any_assets: "1", f: { "named_collection_ssim" => [ "Gift 1" ] }, search_field: "all_fields" }, cards.first.query)
    assert_match %r{\A/browse/named-collections/gift-1-}, cards.first.path
    assert cards.all?(&:image)
  end

  test "a value whose records show no picture is passed over for the next" do
    values = [ [ "Withheld", 50 ], [ "Seen", 40 ], [ "Sensitive", 30 ] ]
    records = { "Withheld" => [ withheld_record("w") ], "Seen" => [ view_only_record("s") ], "Sensitive" => [ sensitive_record("x") ] }

    cards = with_canned_search(index(values: values, records: records)) { |_seen| Browse::Cards.wall(hub("named-collections")) }

    assert_equal [ "Seen" ], cards.map(&:label)
  end

  test "no picture is shown twice" do
    values = [ [ "A", 50 ], [ "B", 40 ] ]
    shared = view_only_record("same")
    cards = with_canned_search(index(values: values, records: { "A" => [ shared ], "B" => [ shared ] })) { |_seen| Browse::Cards.wall(hub("collections")) }

    assert_equal [ "A" ], cards.map(&:label)
  end

  test "when the index cannot answer there are no cards" do
    with_solr_down { assert_empty Browse::Cards.wall(hub("named-collections")) }
  end
end
