require "test_helper"
require_relative "../support/outages"

# The home page's "Explore the collections" section: ways into the records that do not need a search term (as Google Arts & Culture and
# Europeana offer). The numbers come from Solr and are kept like the header menu's (ExploreEntryPoints).
class HomeExploreTest < ActionDispatch::IntegrationTest
  include Outages

  PATH = "/digital-assets/thumbs/0000_013_1_pf.jpg"
  COUNTS = {
    "collections" => [ [ "University Art Collection", 14_537 ], [ "Indigenous Collections", 1540 ] ],
    "kinds" => [ [ "Prints and drawings", 7192, %w[prints drawings] ], [ "Paintings", 2555, [ "paintings" ] ] ],
    "places" => [ [ "Japan", 85 ] ],
    "periods" => { ExploreEntryPoints.period_key(1900, 1999) => 5000, ExploreEntryPoints.period_key(2000, Time.zone.today.year) => 40 }
  }.freeze

  setup do
    @cache = Rails.cache
    Rails.cache = ActiveSupport::Cache::MemoryStore.new
  end

  teardown { Rails.cache = @cache }

  test "the home page ends with Explore the collections: one tile a collection, the Art Collection's one tile among them" do
    Rails.cache.write(ExploreEntryPoints::CACHE_KEY, COUNTS, expires_in: 1.day)

    get "/"

    assert_response :success
    assert_select "section[aria-labelledby=explore-title] h2#explore-title", text: "Explore the collections"
    assert_select "section.explore ul.simple-listing > li.simple-listing__item", count: HomeCollections.museums.size
    assert_select "section.explore h3", text: "University of Melbourne Art Collection"
    assert_select ".home-art-collection", count: 0
    assert_select "main section.home-section", count: 1 # the sections after it are gone (Dean, 3 Dec 2026)
    assert_select ".look-closer, .home-on-this-day, .home-recent", count: 0
    assert_select "footer.site-footer"
  end

  test "the entry points come from the indexed records, with their real counts" do
    needs_solr
    connection = Blacklight.default_index.connection

    counts = ExploreEntryPoints.counts(connection)
    name, count = counts["collections"].first

    in_solr = connection.get("select", params: { q: %(collection_ssim:"#{name}"), rows: 0 }).dig("response", "numFound")
    assert_equal in_solr, count
    assert_not_includes counts["collections"].map(&:first), "[other]"
    label, kind_count, values = counts["kinds"].first
    in_kind = connection.get("select", params: { q: SolrQuery.field("classification_ssim", ExploreEntryPoints.kinds.to_h.fetch(label)), rows: 0 }).dig("response", "numFound")
    assert_equal in_kind, kind_count
    assert_not_empty values
  end

  test "Solr down and nothing kept: the home page still renders, without the section" do
    with_solr_down do
      get "/"
      assert_response :success
      assert_select "section.explore", count: 0
    end
  end
end
