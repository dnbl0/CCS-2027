require "test_helper"

# The home page's collections (HomeCollections): every collection opens its records in the search, filtered to it, and never another
# site (Dean, 7 Dec 2026); the empty results page of a collection with no records here yet names it and offers its University page
class HomeCollectionsTest < ActiveSupport::TestCase
  Helpers = Class.new do
    def search_action_path(query) = "/catalog?#{query.to_query}"
  end

  def item(title) = HomeCollections.museums.find { |each| each.title == title }

  test "every collection but MONIAC has its University page, as the University's listing links it" do
    assert_equal [ "MONIAC Economics Model Machine" ], HomeCollections.museums.reject(&:url).map(&:title)
    assert HomeCollections.museums.filter_map(&:url).all? { |url| url.match?(%r{\Ahttps?://[a-z.]+unimelb\.edu\.au/}) }
  end

  test "the University of Melbourne Art Collection is one tile, searched by its name in the records, with this site's own picture" do
    art = item("University of Melbourne Art Collection")

    assert_equal "University Art Collection", art.value
    assert_equal "site/university-art-collection.jpg", art.image
    assert Rails.root.join("app/assets/images", art.image).file?
    assert_equal "Grainger Museum Collection", item("Grainger Museum Collection").value
  end

  test "every collection opens its own records in the search, never another site" do
    helpers = Helpers.new

    assert_equal "/catalog?any_assets=1&f%5Bcollection_ssim%5D%5B%5D=School+of+Chemistry+Collection&search_field=all_fields",
                 HomeCollections.path(item("School of Chemistry Collection"), helpers)
    assert_equal "/catalog?any_assets=1&f%5Bcollection_ssim%5D%5B%5D=University+Art+Collection&search_field=all_fields",
                 HomeCollections.path(item("University of Melbourne Art Collection"), helpers)
    HomeCollections.museums.each do |each|
      path = HomeCollections.path(each, helpers)
      assert path.start_with?("/catalog?"), each.title
      assert_includes path, { f: { collection_ssim: [ each.value ] } }.to_query, each.title
    end
  end

  test "not_here_yet names the collection of a whole-collection search, and nothing for any other search" do
    whole = ->(value) { { "any_assets" => "1", "search_field" => "all_fields", "f" => { "collection_ssim" => [ value ] } } }

    assert_equal "Visual Cultures Resource Centre", HomeCollections.not_here_yet(whole.call("Visual Cultures Resource Centre")).title
    assert_equal "University of Melbourne Art Collection", HomeCollections.not_here_yet(whole.call("University Art Collection")).title
    assert_nil HomeCollections.not_here_yet(whole.call("A collection the home page does not list"))
    assert_nil HomeCollections.not_here_yet(whole.call("Visual Cultures Resource Centre").merge("q" => "slide"))
    assert_nil HomeCollections.not_here_yet(whole.call("Visual Cultures Resource Centre").merge("range" => { "date_range" => { "begin" => "1900" } }))
    assert_nil HomeCollections.not_here_yet("f" => { "collection_ssim" => [ "Visual Cultures Resource Centre" ], "format" => [ "Object" ] })
    assert_nil HomeCollections.not_here_yet("f" => { "collection_ssim" => [ "Visual Cultures Resource Centre", "Medical History Museum" ] })
    assert_nil HomeCollections.not_here_yet("q" => "skull")
  end
end
