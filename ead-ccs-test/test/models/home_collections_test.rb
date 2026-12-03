require "test_helper"

# The home page's collections (HomeCollections): a collection with records here opens them in the search, filtered to it; one without
# opens its page on the University's sites, never a search that finds nothing (docs/ia-audit-handover.md)
class HomeCollectionsTest < ActiveSupport::TestCase
  Helpers = Struct.new(:values) do
    def landing_path_for(_kind, value) = ("/browse/collections/#{value.parameterize}" if values.include?(value))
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

  test "a collection with records here opens them in the search; one without opens its University page; with neither, the search" do
    helpers = Helpers.new([ "School of Chemistry Collection", "University Art Collection" ])

    assert_equal "/catalog?any_assets=1&f%5Bcollection_ssim%5D%5B%5D=School+of+Chemistry+Collection&search_field=all_fields",
                 HomeCollections.path(item("School of Chemistry Collection"), helpers)
    assert_equal "/catalog?any_assets=1&f%5Bcollection_ssim%5D%5B%5D=University+Art+Collection&search_field=all_fields",
                 HomeCollections.path(item("University of Melbourne Art Collection"), helpers)
    burnley = item("Burnley Campus Archives")
    assert_equal burnley.url, HomeCollections.path(burnley, helpers)
    assert HomeCollections.external?(HomeCollections.path(burnley, helpers))
    assert_match %r{\A/catalog\?}, HomeCollections.path(item("MONIAC Economics Model Machine"), helpers)
  end
end
