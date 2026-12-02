require "test_helper"

# The 2027 prototype is also served as a sub site of the 2026 one, at <2026 address>/2027 (config.ru mounts the app at
# RAILS_RELATIVE_URL_ROOT). Every link and redirect must then stay inside /2027: one that starts at "/" lands on the 2026 site.
class PathPrefixTest < ActionDispatch::IntegrationTest
  PREFIX = "/2027"
  PAGES = [ "/help", "/privacy", "/" ].freeze

  # Production sets RAILS_RELATIVE_URL_ROOT, which Rails copies into relative_url_root for the asset helpers; config.ru's
  # `map` sets SCRIPT_NAME for the route helpers. A test request has neither, so both are given here.
  # The import map caches the script addresses it resolved first (in production the prefix is set before then): start this test
  # without another test's addresses, and leave none of this test's /2027 ones for the next.
  setup do
    @root_before = ActionController::Base.relative_url_root
    ActionController::Base.relative_url_root = PREFIX
    Rails.application.importmap.send(:clear_cache)
  end
  teardown do
    ActionController::Base.relative_url_root = @root_before
    Rails.application.importmap.send(:clear_cache)
  end

  def get_prefixed(path, **options)
    get path, env: { "SCRIPT_NAME" => PREFIX }, **options
  end

  PAGES.each do |page|
    test "#{page}: every link to this site starts with the sub site's address; only the switch's 2026 link leaves it" do
      get_prefixed page
      assert_response :success

      # The "2026 | 2027" switch's 2026 link goes to the 2026 site, at the host's root, on purpose
      assert_equal [ "/" ], css_select("nav.site-version a:not([aria-current])").map { |link| link["href"] }
      switch = css_select("nav.site-version a")
      outside = (css_select("a[href^='/'], link[href^='/'], form[action^='/'], script[src^='/'], img[src^='/']") - switch).filter_map do |node|
        url = node["href"] || node["action"] || node["src"]
        url unless url.start_with?("#{PREFIX}/") || url == PREFIX || url.start_with?("//")
      end
      assert_empty outside.uniq, "links that leave the sub site on #{page}"
    end
  end

  test "the canonical address is the sub site's own" do
    get_prefixed "/help"
    assert_equal "http://www.example.com/2027/help", css_select("link[rel=canonical]").first&.[]("href")
  end

  test "a picture this server holds is addressed inside the sub site, and the address still names its file" do
    address = AssetVersion.url("/digital-assets/thumbs/a.jpg")
    assert_equal "/2027/digital-assets/thumbs/a.jpg", address.split("?").first
    assert_equal "/digital-assets/thumbs/a.jpg", AssetVersion.path(address)
    assert_equal "https://unimelbourne.widen.net/x.jpg", AssetVersion.url("https://unimelbourne.widen.net/x.jpg") # another host: left alone
  end

  test "Request to view links to the sub site's request form" do
    assert_equal "/2027/access-requests/new?document_id=emu_mc-1", AccessPolicy.request_path(SolrDocument.new(id: "emu_mc-1"))
  end

  test "old addresses redirect inside the sub site" do
    { "/contact" => "#{PREFIX}/help#contact-us", "/help/indigenous-data" => "#{PREFIX}/help#indigenous",
      "/help/search-tips" => "#{PREFIX}/catalog/advanced#advanced-search-tips-title", "/stock/abc" => "#{PREFIX}/catalog/abc",
      "/collections" => "#{PREFIX}/browse/collections", "/explore/places" => "#{PREFIX}/browse/places",
      "/stories/csirac-collection" => "#{PREFIX}/browse/stories/csirac-collection", "/access_requests/new" => "#{PREFIX}/access-requests/new" }.each do |old, new|
      get_prefixed old
      assert_response :moved_permanently
      assert_equal new, URI(response.location).then { |u| [ u.path, u.fragment ].compact.join("#") }, old
    end
  end

  test "a collection's old address opens the sub site's results" do
    get_prefixed "/collections/grainger-museum"
    assert_response :moved_permanently
    assert_equal "#{PREFIX}/catalog", URI(response.location).path
  end

  test "literal paths stay inside the sub site; other addresses are left alone" do
    assert_equal "/2027/help#copyright", SitePrefix.path("/help#copyright")
    assert_equal "https://www.unimelb.edu.au/legal", SitePrefix.path("https://www.unimelb.edu.au/legal")
    assert_equal "//cdn.example/x.js", SitePrefix.path("//cdn.example/x.js")
    ActionController::Base.relative_url_root = nil
    assert_equal "/help#copyright", SitePrefix.path("/help#copyright")
  end

  test "the sub site's session cookie has its own name and path, so it never replaces the 2026 site's" do
    assert_equal({ key: "_ccs_session", path: "/" }, SitePrefix.session_cookie(nil))
    assert_equal({ key: "_ccs_session", path: "/" }, SitePrefix.session_cookie(""))
    assert_equal({ key: "_ccs_2027_session", path: "/2027" }, SitePrefix.session_cookie("/2027"))
  end
end
