# frozen_string_literal: true

require "test_helper"
require_relative "../support/env_override"
require_relative "../support/outages"

# The category picture pages, collection and named collection pages, themes and stories (docs/categories-themes-stories.md). Solr is
# not needed: the lists are given to the pages through the cache, as BrowsePagesTest does, and Solr being down is a test of its own.
class DiscoveryPagesTest < ActionDispatch::IntegrationTest
  include EnvOverride

  PICTURE = { "id" => "r1", "title" => "A print", "path" => "https://unimelbourne.widen.net/content/x/jpeg/a.jpeg", "width" => nil, "height" => nil }.freeze

  setup do
    @cache = Rails.cache
    Rails.cache = ActiveSupport::Cache::MemoryStore.new
  end

  teardown { Rails.cache = @cache }

  def seed(slug, rows) = Rails.cache.write(SuppressedRecord.cache_key("categories/v1/#{slug}"), rows, expires_in: 1.day)

  def rows(count) = (1..count).map { |n| { "value" => "Value #{format('%03d', n)}", "count" => 1000 - n, "image" => (PICTURE if n == 1) } }

  def seed_showcase(fq, total: 12, docs: [])
    key = "showcase/v1/#{Digest::SHA256.hexdigest((Array(fq) + [ Showcase::PAGE_HIGHLIGHTS ]).join("\n"))}" # a page asks for its 16 highlights
    Rails.cache.write(SuppressedRecord.cache_key(key), { "total" => total, "docs" => docs,
                                                         "facets" => { "object_type_ssim" => [ [ "Work", 9 ] ], "date_era_ssim" => [ [ "20th century", 12 ] ], "named_collection_ssim" => [] } })
  end

  def seed_hub(slug, values) = Rails.cache.write(SuppressedRecord.cache_key("browse_hubs/v1/#{slug}"), values, expires_in: 1.day)

  def seed_wall(slug, entries) = Rails.cache.write(SuppressedRecord.cache_key("browse_cards/v4/#{slug}/wall/v2"), entries, expires_in: 1.day)

  test "a category page is on the one Browse template: its title, All and A–Z as tabs, a mosaic of its values opening the search" do
    seed_hub("classifications", [ [ "Prints", 8638 ], [ "Paintings", 6840 ] ])
    seed_wall("classifications", [ { "label" => "Prints", "count" => 8000, "total" => 8638, "image" => PICTURE } ])

    get "/browse/classifications"

    assert_response :success
    assert_select "h1.places-page__title", "Classifications"
    assert_select "nav.places-views a.places-views__link", count: 2
    assert_select "nav.places-views a.places-views__link[aria-current=page]", "All"
    assert_select ".mosaic-flow article.explore-card h3 a[href*='f%5Bclassification_ssim%5D%5B%5D=Prints'][href*='any_assets=1']", text: "Prints"
    assert_select ".mosaic-flow article.explore-card .explore-card__intro", 0 # no counts

    get "/browse/classifications", params: { view: "az" }
    assert_equal [ "Prints", "Paintings" ], css_select("a.places-list__link").map { |a| a.text.squish }
    assert_select "nav.places-views a.places-views__link[aria-current=page]", "A–Z"
  end

  test "the collections page links each collection to its own page, from the mosaic and the A–Z list" do
    seed_hub("collections", [ [ "Grainger Museum Collection", 12 ] ])
    seed_wall("collections", [ { "label" => "Grainger Museum Collection", "count" => 12, "image" => PICTURE } ])
    own = "/browse/collections/#{Browse::Slug.build('collections', 'Grainger Museum Collection')}"

    get "/browse/collections"
    assert_select ".mosaic-flow article.explore-card h3 a[href='#{own}']"

    get "/browse/collections", params: { view: "az" }
    assert_select "a.places-list__link[href='#{own}']"
  end

  test "an unknown category is not found, and with the index down and nothing kept the page says so on the same template" do
    get "/browse/nonsense"
    assert_response :not_found

    Outages::SolrDown.active = true
    get "/browse/materials"
    assert_response :service_unavailable
    assert_select "h1", "Materials"
    assert_select ".unavailable-note a", "search all records"
  ensure
    Outages::SolrDown.active = false
  end

  test "the Browse page has a section for each way in, each linking to its one page; the old addresses answer 301" do
    Categories.all.each { |dimension| seed(dimension.slug, rows(5)) }
    picture = { "id" => "r1", "title" => "A print", "path" => "/digital-assets/thumbs/0000_013_1_pf.jpg", "width" => 400, "height" => 300 }
    { "places" => %w[Australia Japan], "periods" => %w[1900–1999] }.each do |slug, labels|
      cards = labels.map { |label| { "label" => label, "count" => 5, "image" => picture, "first" => (1900 if slug == "periods"), "last" => (1999 if slug == "periods") }.compact }
      Rails.cache.write(SuppressedRecord.cache_key("browse_cards/v4/#{slug}"), cards, expires_in: 1.day)
    end

    get "/browse"

    assert_response :success
    { "collections" => "/browse/collections", "object-types" => "/browse/object-types", "classifications" => "/browse/classifications",
      "materials" => "/browse/materials", "places" => "/browse/places", "periods" => "/browse/time", "named-collections" => "/browse/named-collections" }.each do |slug, path|
      assert_select "section.browse-#{slug} a.home-section__link[href='#{path}']"
    end
    # Places and Time show what their pages show (places; centuries and decades), named as their pages are
    assert_select "section.browse-places h2", "Places"
    assert_select "section.browse-places article.explore-card h3", text: "Australia"
    assert_select "section.browse-periods h2", "Time"
    # the other ways in, Discover among them, each by its page's own name
    assert_select "section.browse-more a.browse-more__link[href='/browse/colours']", "Colours"
    assert_select "section.browse-more a.browse-more__link[href='/browse/discover']"

    { "/browse/categories" => "/browse", "/browse/categories/regions" => "/browse/places", "/browse/categories/eras" => "/browse/time",
      "/browse/categories/object-types" => "/browse/object-types", "/browse/categories/materials?sort=az" => "/browse/materials?sort=az",
      "/explore/colours?colour=teal" => "/browse/colours?colour=teal", "/browse/periods" => "/browse/time", "/collections" => "/browse/collections",
      "/saved_searches" => "/saved-searches", "/search_history" => "/search-history" }.each do |old, new|
      get old
      assert_redirected_to new
      assert_response :moved_permanently
    end
  end

  # rows each with a picture of its own (a different file each, so none is a repeat); eras named so their time order differs from their counts
  def pictured(slug, count)
    (1..count).map do |n|
      value = slug == "eras" ? "#{count - n + 1}th century" : "#{slug} #{n}"
      { "value" => value, "count" => 1000 - n, "image" => PICTURE.merge("id" => "#{slug}-#{n}", "path" => "https://unimelbourne.widen.net/content/x/jpeg/#{slug}-#{n}.jpeg?w=600") }
    end
  end

  test "the Browse page on the home page's layouts: stacks and clusters, two on bands of colour, no picture twice" do
    Categories.all.each { |dimension| seed(dimension.slug, pictured(dimension.slug, 9)) }

    get "/browse"

    # every way in has a section (BrowseHubs: collections, object types, classifications, materials, places, periods, makers,
    # subjects, named collections), then More ways in. The hubs' sections (places, periods, makers, subjects) come from the index,
    # so they are there only when it answers; the categories' sections are given here.
    %w[collections object-types classifications materials named-collections more].each do |slug|
      assert_select "main.categories-page > section.home-section.browse-section.browse-#{slug}", 1
    end
    assert_select "section.browse-object-types.home-section--tinted ul.stack:not(.stack--bare) li.stack__item", 5
    assert_select "section.browse-classifications ul.cluster[data-count='4'] li", 4
    assert_select "section.browse-materials ul.stack.stack--bare li.stack__item", 4
    assert_select "section.browse-collections.home-section--tinted ul.cluster[data-count='4']"
    assert_select "section.browse-named-collections ul.stack li.stack__item", 5
    pictures = css_select("main img").map { |img| File.basename(URI(img["src"]).path) } # every picture, by its file name
    assert_equal pictures.uniq, pictures, "no picture twice"
  end

  test "a collection page has the placeholder introduction, its highlights, links that narrow its search, and its records in the search" do
    seed("collections", [ { "value" => "Grainger Museum Collection", "count" => 12, "image" => nil } ])
    seed_showcase([ 'collection_ssim:("Grainger Museum Collection")' ])
    slug = Browse::Slug.build("collections", "Grainger Museum Collection")

    get "/browse/collections/#{slug}"

    assert_response :success
    assert_select "h1", "Grainger Museum Collection"
    assert_select "[data-placeholder-wording]", text: /Lorem ipsum/
    assert_select "a.btn[href*='f%5Bcollection_ssim%5D%5B%5D=Grainger+Museum+Collection']", text: "See all records"
    assert_select ".place-section a[href*='f%5Bobject_type_ssim%5D%5B%5D=Work']", text: /\AWork/ # a tile, or a link where it has no picture
    assert_select "link[rel='canonical'][href$='/browse/collections/#{slug}']"

    get "/browse/collections/wrong-words-#{slug.split('-').last}"
    assert_redirected_to "/browse/collections/#{slug}"

    get "/browse/collections/grainger-0000000000"
    assert_response :not_found
  end

  test "themes are listed on the Stories page (the old /themes answers 301 to it), and a theme page shows its records and opens its search" do
    theme = Themes.find("grainger-in-the-1920s")
    seed_showcase(theme.fq)

    get "/themes"
    assert_redirected_to "/browse/stories#themes"
    get "/browse/stories"
    assert_response :success
    assert_select "section#themes h2", "Themes"
    Themes.all.each { |each_theme| assert_select "a[href='/browse/themes/#{each_theme.slug}']", text: each_theme.title }

    get "/browse/themes/grainger-in-the-1920s"
    assert_response :success
    assert_select "h1", theme.title
    assert_select "a.btn[href*='range%5Bdate_start_isi%5D%5Bbegin%5D=1920'][href*='f%5Bcollection_ssim%5D']"

    get "/browse/themes/no-such-theme"
    assert_response :not_found
  end

  test "stories are listed (drafts left out), and a story is shown with its text even when the index cannot answer" do
    Outages::SolrDown.active = true
    get "/browse/stories"
    assert_response :success
    assert_select "a[href='/browse/stories/csirac-collection']"
    assert_select "a[href='/browse/stories/example-story']", count: 0 # a draft is not listed; its address still works

    get "/browse/stories/example-story"
    assert_response :success
    assert_select "h1", "Example story (placeholder)"
    assert_select ".story__text h2", text: "Lorem ipsum"
    assert_select ".story__text script", count: 0

    get "/browse/stories/no-such-story"
    assert_response :not_found
  ensure
    Outages::SolrDown.active = false
  end

  test "the new pages are indexed with a canonical address, and are in the sitemap" do
    seed("collections", [ { "value" => "Grainger Museum Collection", "count" => 12, "image" => nil }, { "value" => "Tiny", "count" => 2, "image" => nil } ])
    seed("classifications", rows(2))
    with_env("SEO_INDEXING" => "on") do
      get "/browse/classifications", params: { sort: "az" }
      assert_select "meta[name='robots']:not([content*='noindex'])"
      assert_select "link[rel='canonical'][href='http://www.example.com/browse/classifications']"

      Rails.cache.write(SuppressedRecord.cache_key("sitemap/records/v1"), []) # the record pages, as if already listed
      get "/sitemaps/1.xml"
    end

    assert_response :success
    %w[/browse/classifications /browse/time /browse/places /browse/colours /browse/stories].each do |path|
      assert_includes response.body, "<loc>http://www.example.com#{path}</loc>", path
    end
    assert_includes response.body, "/browse/collections/#{Browse::Slug.build('collections', 'Grainger Museum Collection')}"
    assert_not_includes response.body, Browse::Slug.build("collections", "Tiny") # fewer than 5 records
    assert_not_includes response.body, "/browse/themes/grainger-in-the-1920s" # placeholder wording: kept out until it is written
    assert_not_includes response.body, "/browse/categories"
  end

  test "the header's Browse menu opens the browse page and every way in, in the Browse page's order; Saved explains saving and compares" do
    get "/browse/stories"

    assert_select "#site-nav-browse a[href='/browse']"
    # every Browse page from the one list, in the Browse page's order, then Stories (with the themes) and Discover
    expected = %w[/browse/collections /browse/object-types /browse/classifications /browse/materials /browse/places /browse/time /browse/makers
                  /browse/subjects /browse/named-collections /browse/colours /browse/stories /browse/discover]
    assert_equal expected, css_select("#site-nav-browse li a").map { |link| link["href"] }
    assert_select "#site-nav-saved a[href='/compare']", text: "Compare images"
    assert_select "#site-nav-saved a[href='/search-history']"
    assert_select "#site-nav-saved a[href='/lists#how-saving-works']", text: "How saving and sharing work"
  end

  test "the lists page explains Save, Add to list and shared galleries" do
    get "/lists"

    assert_select "section#how-saving-works h2", "How saving and sharing work"
    assert_select "#how-saving-works ol li", count: 3
  end
end
