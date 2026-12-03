# frozen_string_literal: true

require "test_helper"
require_relative "../support/outages"

# The Browse pages: /browse and its collections and named collections pages (CCS-19). The other ways in were removed on 3 Dec 2026.
class BrowsePagesTest < ActionDispatch::IntegrationTest
  include Outages
  VALUES = [ [ "Grimwade Bequest", 120 ], [ "Herbst Posters", 40 ], [ "Buxton Collection", 3 ], [ "Ewing Gift", 1 ], [ "1973 Gift", 1 ] ].freeze

  setup do
    @cache = Rails.cache
    Rails.cache = ActiveSupport::Cache::MemoryStore.new
  end

  teardown { Rails.cache = @cache }

  def seed(slug, values) = Rails.cache.write("browse_hubs/v1/#{slug}", values, expires_in: 1.day)

  test "the Browse page offers only the approved ways in: collections, named collections, stories and Discover" do
    with_solr_down { get "/browse" }

    assert_response :success
    assert_select "h1", "Browse the collections"
    assert_select "section.browse-makers, section.browse-subjects, section.browse-places, section.browse-periods, section.browse-object-types", count: 0
    assert_select "section.browse-more h2", "More ways in"
    assert_select "section.browse-more a.browse-more__link", count: 2
    assert_select "section.browse-more a[href='/browse/colours']", count: 0
  end

  test "the removed Browse pages are not found" do
    %w[/browse/object-types /browse/classifications /browse/materials /browse/places /browse/time /browse/colours /browse/makers /browse/subjects
       /browse/makers/ramsay-hugh-abc123 /browse/periods/1900-1999 /explore/time].each do |path|
      get path
      assert_response :not_found, path
    end
  end

  test "a way in lists the most common values first, each opening its own page, with no count" do
    seed("named-collections", VALUES)

    get "/browse/named-collections", params: { view: "az" } # every Browse page opens on "All", the mosaic; the list is "A–Z"

    assert_response :success
    assert_select "h1", "Named collections"
    links = css_select("a.places-list__link").map { |a| a.text.squish }
    assert_equal [ "Grimwade Bequest", "Herbst Posters", "Buxton Collection", "Ewing Gift", "1973 Gift" ], links # names only: the site shows no counts
    assert_select "a.places-list__link[href^='/browse/named-collections/grimwade-bequest-']"
  end

  test "a letter shows the values that start with it, alphabetically, and says which letter it is" do
    seed("named-collections", VALUES)

    get "/browse/named-collections", params: { letter: "B" }

    assert_select "a.places-list__link", count: 1
    assert_select "a.places-list__link", text: /Buxton/
    assert_select "nav.places-letters a[aria-current='page']", text: "B"
    assert_select "nav[aria-label='Browse by letter'] a", text: "Z", count: 0 # only letters that have records
  end

  test "a letter that does not exist is the default list, not an error" do
    seed("named-collections", VALUES)

    get "/browse/named-collections", params: { letter: "<script>", view: "az" }

    assert_response :success
    assert_select "a.places-list__link", count: 5
  end

  test "an unknown way in is not found" do
    get "/browse/nonsense"

    assert_response :not_found
  end

  test "with Solr down and nothing kept the page says so, instead of failing" do
    original = SolrGuard.method(:run)
    SolrGuard.define_singleton_method(:run) { |*| raise Errno::ECONNREFUSED }
    begin
      get "/browse/named-collections"
    ensure
      SolrGuard.define_singleton_method(:run, original)
    end

    assert_response :service_unavailable
    assert_select "h1", "Named collections"
    assert_select ".unavailable-note", /cannot be shown right now\. Please try again in a few minutes/ # the one sentence
  end

  test "the home page's Explore the collections links to the full list of collections" do
    Rails.cache.write(ExploreEntryPoints::CACHE_KEY, { "collections" => [ [ "University Art Collection", 1 ] ] }, expires_in: 1.day)

    get "/"

    assert_select "section.explore a.home-section__link[href='/browse/collections']"
  end

  # --- The filter box ---

  test "the type-to-filter box is a plain GET form, narrows the list and says when nothing matches" do
    seed("named-collections", [ [ "Grimwade Bequest", 20 ], [ "Grimes Gift", 5 ], [ "Ewing Gift", 9 ] ])

    get "/browse/named-collections", params: { filter: "grim" }

    assert_select "form[method=get][action='/browse/named-collections'] input[type=search][name=filter][value=grim]"
    assert_select "form label[for=filter]"
    assert_equal [ "Grimwade Bequest", "Grimes Gift" ], css_select("a.places-list__link").map { |a| a.text.squish }
    get "/browse/named-collections", params: { filter: "zzz" }
    assert_select ".browse-empty", /No named collection matches “zzz”/
  end

  test "a long list under a letter is paged" do
    seed("named-collections", (1..130).map { |n| [ "Gift #{format('%03d', n)}", n ] })

    get "/browse/named-collections", params: { letter: "G" }
    assert_select "a.places-list__link", count: BrowseList::PAGE_SIZE
    assert_select "nav.browse-pager a[rel=next]"
    get "/browse/named-collections", params: { letter: "G", page: 2 }
    assert_select "a.places-list__link", count: 10
  end
end
