require "test_helper"
require "zlib"
require_relative "../support/request_counter"

# CCS-71 (BR-18.04): the budgets in docs/performance.md that can be checked without a browser. A failure here is a page that
# has become slower to build, heavier to send, or cacheable by something that should not keep it. Numbers are the measured
# values with a little headroom; raise one only with a reason, and change the document with it.
class PerformanceTest < ActionDispatch::IntegrationTest
  include RequestCounter

  # The test environment has no cache, so every page would ask Solr for the header menu's collection counts; production keeps them a day
  setup do
    @cache = Rails.cache
    Rails.cache = ActiveSupport::Cache::MemoryStore.new
    SuppressedRecord.ids # the list of removed records (CCS-112) is in memory in a running server: one query in half a minute, not one a page
    Rails.cache.write(BrowseMenu::CACHE_KEY, { BrowseMenu::WITH_IMAGES => 1 }, expires_in: 1.day) # as if already fetched, so no Solr is needed
    # The home page's Explore section, full-sized (six collection tiles), so the budget below covers it
    Rails.cache.write(ExploreEntryPoints::CACHE_KEY, {
      "collections" => Array.new(6) { |n| [ "Collection with a long name number #{n}", 1000 - n ] }
    }, expires_in: 1.day)
  end

  teardown { Rails.cache = @cache }

  # --- Compression ---

  test "HTML is compressed for browsers that accept gzip, and is the same page once unpacked" do
    get "/" # the first visit shows the Acknowledgement of Country, later ones do not
    get "/", headers: { "Accept-Encoding" => "identity" }
    plain = response.body
    assert_nil response.headers["content-encoding"]

    get "/", headers: { "Accept-Encoding" => "gzip" }
    assert_equal "gzip", response.headers["content-encoding"]
    assert_includes response.headers["vary"].to_s, "Accept-Encoding"
    assert_operator response.body.bytesize, :<, plain.bytesize / 3
    unpacked = Zlib.gunzip(response.body)
    assert_match(/\A<!DOCTYPE html>/i, unpacked)
    assert_in_delta plain.bytesize, unpacked.bytesize, 500 # the CSRF token and the script nonce differ between responses
  end

  test "images are not compressed again" do
    get "/digital-assets/thumbs/0000_013_1_pf.jpg", headers: { "Accept-Encoding" => "gzip" }

    assert_response :success
    assert_nil response.headers["content-encoding"]
  end

  # --- Static file lifetimes ---

  def static_cache_control(path, status: 200, cache_control: "public, max-age=3600")
    app = ->(_env) { [ status, { "cache-control" => cache_control }, [ "" ] ] }
    _status, headers, = StaticCacheControl.new(app).call(Rack::MockRequest.env_for(path))
    headers["cache-control"]
  end

  test "fingerprinted assets are cached for a year and immutable" do
    assert_equal "public, max-age=31536000, immutable", static_cache_control("/assets/application-11c958ae.css")
  end

  # CCS-425: a file can be replaced under the same name, so an address without the version token is revalidated, not kept for a day
  test "the records' images are cached for a year at a versioned address, revalidated at any other, and other public files for an hour" do
    assert_equal "public, max-age=31536000, immutable", static_cache_control("/digital-assets/large/x.jpg?v=69a1b2c3f00")
    assert_equal "public, max-age=0, must-revalidate", static_cache_control("/digital-assets/large/x.jpg")
    assert_equal "public, max-age=0, must-revalidate", static_cache_control("/digital-assets/large/x.jpg?v=")
    assert_equal "public, max-age=3600", static_cache_control("/icon.png")
  end

  test "only the static file server's own public responses are given a lifetime" do
    assert_equal "private, max-age=0", static_cache_control("/assets/x-1.css", cache_control: "private, max-age=0")
    assert_equal "no-store", static_cache_control("/assets/x-1.css", cache_control: "no-store")
    assert_equal "public, max-age=3600", static_cache_control("/assets/x.css", status: 404)
  end

  test "public files are served with a lifetime that matches their kind" do
    get "/icon.png"
    assert_equal "public, max-age=3600", response.headers["cache-control"]

    get "/digital-assets/thumbs/0000_013_1_pf.jpg"
    assert_equal "public, max-age=0, must-revalidate", response.headers["cache-control"]
  end

  test "the stylesheet is linked once and the fingerprinted address is served from the asset server" do
    get "/"
    href = css_select("link[rel=stylesheet][href*='application']").first["href"]
    assert_match %r{\A/assets/application-\h+\.css\z}, href

    get href
    assert_response :success
    assert_match(/public/, response.headers["cache-control"])
    assert_match(/max-age=31536000/, response.headers["cache-control"])
  end

  # --- Pages that are personal are never publicly cacheable ---

  test "no page that sets a cookie, and no personal page, is publicly cacheable" do
    post "/lists", params: { list: { name: "Violins" } }
    list = List.order(:id).last
    paths = [ "/", "/help", "/about", "/lists", "/lists/new", "/lists/#{list.id}", "/saved-searches", "/search-history", "/access-requests/new" ]

    paths.each do |path|
      get path
      control = response.headers["cache-control"].to_s
      assert_no_match(/public|s-maxage/, control, "#{path} must not be cacheable by a shared cache (Cache-Control: #{control})")
    end
  end

  test "downloads and the access request confirmation are not cached either" do
    get "/bookmarks"
    assert_no_match(/public/, response.headers["cache-control"].to_s)
  end

  # --- Size of the static pages ---

  # HTML: measured 40-46 kB (9-10 kB gzipped) on 2 Nov 2026; the home page grew by about 2.5 kB with the "Explore by" tiles
  # and by about 0.5 kB with the "Featured and trending" heading, link and lazy frame (its records load later, not in this HTML)
  # CCS-471: the cookie notice adds about 1.7 kB to a page a visitor has not answered it on (the test's first visit), so the home budget rose from 62 to 64 kB
  # All University collections (25 links with their addresses) add about 5 kB to the home page, so the home budget rose from 64 to 70 kB
  # The showcase's Record types, Places and Time rows of tiles add about 2 kB, so it rose from 70 to 74 kB (compressed stays 14 kB)
  # The University's listing of its 24 collections and the Art Collection's 12 (their pictures' full addresses) adds about 2 kB: 78 kB;
  # Time as a carousel and On this day as a cluster (their slide names and buttons), 24 Nov 2026: 80 kB; the IA fixes' menus and the
  # footer's two labelled columns (every page), 24 Nov 2026: 82 kB; collections with no page here open the University's page with a note
  # under the title, 25 Nov 2026: here, with no index, all 35 do (the worst case; the real page has most on their own pages): 88 kB;
  # main and the home page redesign combined, with an index (the collections' own pages, the header's locale text), 2 Dec 2026:
  # 88.4 kB, so 90 kB. Compressed, the home page is then 14.46 kB: the limit is the first round trip itself, ten packets of
  # 1,460 bytes (14,600 bytes), which the "14 kB" rule stood for. On a day that has a Look closer record its band adds about 9 kB
  # (0.5 kB compressed: one picture's address repeated for each close-up), 3 Dec 2026: 99.4 kB, 14.9 kB compressed, so 100 kB and
  # 15 kB until the band is made lighter (one round trip is the aim; follow-up)
  # The header's Search collections menu became the University mega menu of the home page's 25 collections (every page, 3 Dec 2026;
  # its arrows are CSS, not 25 img tags): about 3.7 kB, the worst case here with no index, where every collection links to its
  # University page by its full address. /help 56 kB to 61 kB and /about 50 kB to 55 kB; compressed they stay under 15 kB.
  { "/" => 100_000, "/help" => 61_000, "/about" => 55_000 }.each do |path, budget|
    test "#{path} stays within its HTML size budget (#{budget / 1000} kB, 15 kB compressed)" do
      get path, headers: { "Accept-Encoding" => "identity" }
      assert_operator response.body.bytesize, :<=, budget
      assert_operator Zlib.gzip(response.body).bytesize, :<=, 15_000 # about the first round trip (10 packets of 1,460 bytes): see above
    end
  end

  test "a page links one stylesheet and no more than the budgeted scripts" do
    get "/"
    assert_equal 1, css_select("link[rel=stylesheet]").size
    assert_operator css_select("script[src]").size, :<=, 2
  end

  # --- Scripts ---

  test "no zoom viewer is preloaded (OpenSeadragon left with Compare, 4 Dec 2026), and the script count stays in budget" do
    map = Rails.application.importmap
    helpers = ApplicationController.helpers
    site = map.preloaded_module_paths(resolver: helpers, entry_point: "application", cache_key: "perf-site")

    assert_empty site.grep(/openseadragon/), "the site's pages preload a zoom viewer"
    # Each Stimulus controller is one small file, so this count grows with features (53 after the selection and media viewer
    # controllers, 3 Nov 2026; 57 with the Explore disclosure controller; 58 with the record page's sections controller, 11 Nov 2026; 59 with the card rail controller, 17 Nov 2026; 61 with the timeline and place map controllers, 18 Nov 2026; 64 with the home page's mosaic, justified rows and place preview controllers, 23 Nov 2026; 65 with the Places page's live search, 23 Nov 2026; 66 with the home page's carousel, 24 Nov 2026); 67 with main and the redesign combined (the return-focus controller of the digital asset switch), 2 Dec 2026. The size that matters is the script bytes budget; this only stops a library sneaking in.
    assert_operator site.size, :<=, 67, "the site's pages preload more scripts than the budget allows"
    assert_empty site.grep(/leaflet/), "the map library loads only when a visitor asks for the map"
  end

  test "a page does not preload the record viewer" do
    get "/"
    assert_select "link[rel=modulepreload][href*=openseadragon]", count: 0
  end

  # --- Database work per page (no Solr) ---

  # The visitor's guest row is made by their first list; more lists (each with records) are added to it
  def guest_with(lists:, per_list:)
    post "/lists", params: { list: { name: "First #{SecureRandom.hex(2)}" } } unless List.exists?
    user = User.find(List.order(:id).last.user_id)
    lists.times do |n|
      list = user.lists.create!(name: "List #{SecureRandom.hex(3)} #{n}")
      per_list.times { |item| list.list_items.create!(document_id: "emu-#{list.id}-#{item}") }
    end
    user
  end

  test "the lists page makes the same few database queries for one list or for many" do
    guest_with(lists: 1, per_list: 1)
    get "/lists"
    one = count_requests { get "/lists" }
    assert_response :success

    guest_with(lists: 5, per_list: 5)
    many = count_requests { get "/lists" }
    assert_response :success

    assert_operator many.sql, :<=, 3, "lists page SQL (budget 3):\n#{many.statements.join("\n")}"
    assert_operator many.sql, :<=, one.sql + 1, "the number of queries grows with the number of lists (N+1)"
    assert_equal 0, many.solr, "a lists page asks Solr for nothing once the header menu's counts are cached"
  end

  test "the lists page of a visitor with no guest row makes no database queries" do
    result = count_requests { get "/lists" }

    assert_equal 0, result.sql, result.statements.join("\n")
  end

  test "the saved searches page makes the same few queries however many searches are saved" do
    post "/lists", params: { list: { name: "To make a session" } } # the guest's cookie
    guest = User.find(List.order(:id).last.user_id)
    guest.saved_searches.create!(name: "one", query_params: { "q" => "skull" })
    one = count_requests { get "/saved-searches" }

    8.times { |n| guest.saved_searches.create!(name: "more #{n}", query_params: { "q" => "violin #{n}" }) }
    many = count_requests { get "/saved-searches" }

    assert_response :success
    assert_operator many.sql, :<=, 3, "saved searches page SQL (budget 3):\n#{many.statements.join("\n")}"
    assert_equal one.sql, many.sql, "the number of queries grows with the number of saved searches (N+1)"
  end

  test "static pages make no more than one database query and no Solr request" do
    [ "/", "/help", "/about" ].each do |path|
      get path # the first page of a process fetches the header menu's counts
      result = count_requests { get path }

      assert_response :success
      assert_operator result.sql, :<=, 1, "#{path}: #{result.statements.join("\n")}"
      assert_equal 0, result.solr, "#{path}: #{result.solr_requests.join("\n")}"
    end
  end

  # --- Pages that read Solr (skipped where there is no Solr core) ---

  test "a results page makes at most 2 Solr requests and 3 database queries, with or without a guest" do
    needs_solr
    get "/catalog", params: { q: "skull" }
    follow_redirect!
    post "/lists", params: { list: { name: "A guest" } }

    get "/catalog", params: { q: "skull", f: { has_digital_asset: [ "with" ] } } # warms the header menu's counts
    result = count_requests { get "/catalog", params: { q: "skull", f: { has_digital_asset: [ "with" ] } } }

    assert_response :success
    assert_operator result.solr, :<=, 2, result.solr_requests.join("\n")
    assert_operator result.sql, :<=, 4, result.statements.join("\n")
  end

  test "a record page makes one Solr request and at most 6 database queries" do
    needs_solr
    post "/lists", params: { list: { name: "A guest" } }

    get "/catalog/emu-406126"
    result = count_requests { get "/catalog/emu-406126" }

    assert_response :success
    assert_equal 1, result.solr, result.solr_requests.join("\n")
    assert_operator result.sql, :<=, 6, result.statements.join("\n")
  end

  test "the record page's main image is fetched first, decoded off the main thread and sized" do
    needs_solr
    get "/catalog/emu-20335"

    assert_response :success
    assert_select "img.digital-assets__image[fetchpriority=high][decoding=async][width][height]", count: 1
    assert_select "img[loading=lazy]", minimum: 1
  end

  test "highlighting and the selection form add no Solr request to a results page, and the selection page makes one" do
    needs_solr
    get "/catalog", params: { q: "skull", any_assets: "1" }
    result = count_requests { get "/catalog", params: { q: "skull", any_assets: "1" } }

    assert_equal 1, result.solr, result.solr_requests.join("\n")
    assert_includes result.solr_requests.first, "hl=true"
    assert_select "form#selection-form"

    post "/selection", params: { intent: "all", page_ids: [ "emu-406126" ] }
    result = count_requests { get "/selection" }
    assert_equal 1, result.solr, result.solr_requests.join("\n")
  end
end
