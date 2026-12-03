require "test_helper"

class LandingTest < ActionDispatch::IntegrationTest
  test "the front page is the home page" do
    get "/"

    assert_response :success
    assert_select "body.page-home h1", "Collections Navigator"
    assert_select ".ccs-hero__search search form"
    assert_select ".ccs-hero__search a.advanced_search[href=?]", "/catalog/advanced"
    assert_select ".home-collections, .collection-directory, .home-discover", count: 0
    assert_select ".home-about__statement", count: 1
    assert_select ".ccs-section--help, .ccs-section--faq", count: 0
  end

  test "a bare search page goes to the home page with the hero search" do
    get "/catalog"

    assert_redirected_to "/"
  end

  test "every page carries the sticky strip: the title, the same search bar and Advanced search, hidden until the banner has scrolled away" do
    [ "/", "/help", "/about" ].each do |path|
      get path

      assert_select ".sticky-search[data-controller=sticky-search][inert][aria-hidden=true]", count: 1
      assert_select ".sticky-search a.site-header__title[href=?]", "/", text: "Collections Navigator"
      assert_select ".sticky-search form.search-query-form[action=?][method=get]", "/catalog"
      assert_select ".sticky-search select[name=search_field]#sticky_search_field"
      assert_select ".sticky-search input[name=q]#sticky_q"
      assert_select ".sticky-search button#sticky-search-submit"
      assert_select ".sticky-search auto-complete[src=?][for=sticky-autocomplete-popup]", "/catalog/suggest"
      assert_select ".sticky-search ul#sticky-autocomplete-popup[role=listbox]"
      assert_select ".sticky-search a.advanced_search[href^=?]", "/catalog/advanced"
    end
  end

  test "the sticky bar keeps the current query, as a removable tag like the banner's" do
    get "/catalog", params: { q: "skull", any_assets: "1", search_field: "all_fields" }

    assert_select ".sticky-search .search-terms__tag", text: "skull"
    assert_select ".sticky-search input[type=hidden][name='terms[]'][value=skull]"
    assert_select ".sticky-search input#sticky_q[placeholder='Add additional search terms to broaden your search...']"
  end

  test "words typed beside the tags broaden the search: one query, the new words another term joined with OR" do
    get "/catalog", params: { terms: [ "skull" ], q: "jaw bone", search_field: "all_fields", f: { collection_ssim: [ "Medical History Museum" ] } }

    assert_response :redirect
    target = Rack::Utils.parse_nested_query(URI(response.location).query)
    assert_equal "skull OR (jaw bone)", target["q"]
    assert_nil target["terms"]
    assert_equal [ "Medical History Museum" ], target.dig("f", "collection_ssim")
    assert_equal "all_fields", target["search_field"]
  end

  test "no id is used twice on the page with the sticky strip, with the search banner" do
    get "/catalog", params: { q: "skull", any_assets: "1", search_field: "all_fields" }

    ids = css_select("[id]").map { |node| node["id"] }
    assert_equal [], ids.tally.select { |_, n| n > 1 }.keys
  end
end
