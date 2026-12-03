# frozen_string_literal: true

require "test_helper"

# The home page's Explore section's collections (config/explore_kinds.yml): what is kept from Solr, and what is drawn from it
class ExploreEntryPointsTest < ActiveSupport::TestCase
  def response(collections: [])
    { "facet_counts" => { "facet_fields" => { "collection_ssim" => collections.flatten(1) } } }
  end

  test "collections: the hidden value, the very small ones and everything over the limit are left out, most records first" do
    list = [ [ "University Art Collection", 14_537 ], [ "[other]", 5000 ], [ "Medical History Museum", 13_979 ], [ "University of Melbourne", 4 ],
             [ "Grainger Museum Collection", 12_849 ], [ "Henry Forman Atkinson Dental Museum", 5331 ], [ "Indigenous Collections", 1540 ],
             [ "Harry Brookes Allen Museum of Anatomy and Pathology", 1331 ], [ "Another collection", 900 ] ]
    counts = ExploreEntryPoints.parse(response(collections: list))
    names = counts["collections"].map(&:first)

    assert_equal 6, names.size
    assert_not_includes names, "[other]"
    assert_not_includes names, "University of Melbourne"
    assert_not_includes names, "Another collection"
    assert_equal "University Art Collection", names.first
  end

  test "the tints go round in order, and tile counts are exact numbers" do
    pairs = Array.new(7) { |n| [ "Collection #{n}", 1000 + n ] }
    tiles = ExploreEntryPoints.overview({ "collections" => pairs }).collections

    assert_equal [ 1, 2, 3, 4, 5, 6, 1 ], tiles.map(&:tint)
    assert_equal 1003, tiles[3].count
  end

  test "no counts at all (Solr down and nothing kept): an empty overview, so no section" do
    assert_not ExploreEntryPoints.overview({}).any?
  end

  test "Solr down and nothing kept gives no counts" do
    original_cache = Rails.cache
    Rails.cache = ActiveSupport::Cache::MemoryStore.new
    assert_equal({}, ExploreEntryPoints.counts(Object.new.tap { |c| c.define_singleton_method(:get) { |*| raise Errno::ECONNREFUSED } }))
  ensure
    Rails.cache = original_cache
  end

  test "the all-collections tiles are named exactly as config/university_collections.yml, so each one opens its records" do
    directory = UniversityCollections.send(:configured).map { |row| row["facet_value"] || row.fetch("name") }

    assert_equal directory.sort, ExploreEntryPoints::FILM_COLLECTIONS.map(&:first).sort
  end
end
