require "test_helper"

class SearchBannerTest < ViewComponent::TestCase
  def render_banner(url)
    with_controller_class(CatalogController) do
      with_request_url(url) { render_inline(NexusCcs::SearchBannerComponent.new(blacklight_config: CatalogController.blacklight_config)) }
    end
  end

  test "the banner attaches the select dropdown controller (the Advanced search link is a plain navigation, no modal)" do
    render_banner("/catalog?q=art")

    wrapper = page.find(".search-banner__search")
    assert_equal "select-dropdown", wrapper["data-controller"]
    assert_equal "select.search-field", wrapper["data-select-dropdown-selector-value"]
    assert_nil page.find_link("Advanced search")["data-blacklight-modal"]
  end

  test "the query is a removable tag in the field, kept with the form as terms[], so the form works without JavaScript" do
    render_banner("/catalog?q=art&f[collection_ssim][]=Medical+History+Museum&search_field=all_fields")

    assert_selector ".search-terms-field ul.search-terms[aria-label='Your search terms'] li.search-terms__tag", count: 1, text: "art"
    assert_selector "input[type=hidden][name='terms[]'][value=art]", visible: :all
    # the field is empty, for words to add that broaden the search
    assert_selector "input[name=q][placeholder='Add additional search terms to broaden your search...']"
    assert_no_selector "input[name=q][value=art]"
    remove = page.find("a.search-terms__remove[aria-label='Remove the search term art']")[:href]
    params = Rack::Utils.parse_nested_query(URI(remove).query)
    assert_equal "", params["q"], "the search without its one term"
    assert_equal [ "Medical History Museum" ], params.dig("f", "collection_ssim"), "a tag's removal keeps the filters"
    assert_equal "all_fields", params["search_field"]
  end

  test "several terms are several tags; removing one keeps the others" do
    render_banner("/catalog?q=%28art+deco%29+OR+bauhaus")

    assert_equal [ "art deco", "bauhaus" ], page.all(".search-terms__text").map(&:text)
    href = page.find("a.search-terms__remove[aria-label='Remove the search term art deco']")[:href]
    assert_equal "bauhaus", Rack::Utils.parse_nested_query(URI(href).query)["q"]
  end

  test "no query: no tags, and the field is the plain search box" do
    render_banner("/catalog?f[collection_ssim][]=Medical+History+Museum")

    assert_no_selector ".search-terms"
    assert_no_selector "input[name='terms[]']", visible: :all
    assert_no_selector "input[name=q][placeholder='Add additional search terms to broaden your search...']"
  end

  test "the banner says which records are shown and for what, as the design has it" do
    response = Blacklight::Solr::Response.new({ "response" => { "numFound" => 14_537, "start" => 0, "docs" => Array.new(40) { |n| { "id" => "r#{n}" } } } }, {}, blacklight_config: CatalogController.blacklight_config)
    with_controller_class(CatalogController) do
      with_request_url("/catalog?q=art") do
        vc_test_controller.instance_variable_set(:@response, response)
        render_inline(NexusCcs::SearchBannerComponent.new(blacklight_config: CatalogController.blacklight_config))
      end
    end

    assert_selector ".search-banner__title", text: "Search the collection"
    assert_selector ".search-banner__desc", text: "1–40 of 14,537 search results for art", exact_text: true
    assert_selector ".search-banner__desc strong", text: "art"
  end

  test "the advanced search link carries the current query as a first all-fields clause" do
    render_banner("/catalog?q=art&f[collection_ssim][]=Medical+History+Museum&page=3")

    href = page.find_link("Advanced search")[:href]
    assert_includes href, "/catalog/advanced"
    assert_includes href, "clause%5B0%5D%5Bfield%5D=all_fields"
    assert_includes href, "clause%5B0%5D%5Bquery%5D=art"
    assert_includes href, "Medical+History+Museum"
    assert_not_includes href, "page="
  end

  test "an existing clause, filter mode, range and sort also carry over to the advanced search link" do
    render_banner("/catalog?clause[0][field]=title&clause[0][query]=portrait&op=should&f[collection_ssim][]=A&f_inclusive[object_type_ssim][]=B&range[date_start_isi][begin]=1900&range[date_start_isi][end]=1950&sort=title")

    href = page.find_link("Advanced search")[:href]
    params = Rack::Utils.parse_nested_query(URI(href).query)

    assert_equal({ "0" => { "field" => "title", "query" => "portrait" } }, params["clause"])
    assert_equal "should", params["op"]
    assert_equal({ "collection_ssim" => [ "A" ] }, params["f"])
    assert_equal({ "object_type_ssim" => [ "B" ] }, params["f_inclusive"])
    assert_equal({ "date_start_isi" => { "begin" => "1900", "end" => "1950" } }, params["range"])
    assert_equal "title", params["sort"]
  end

  test "the filters are a full-width band under the banner on a results page, and not on one that found nothing" do
    found = Blacklight::Solr::Response.new({ "response" => { "numFound" => 12, "start" => 0, "docs" => [ { "id" => "r1" } ] } }, {}, blacklight_config: CatalogController.blacklight_config)
    none = Blacklight::Solr::Response.new({ "response" => { "numFound" => 0, "start" => 0, "docs" => [] } }, {}, blacklight_config: CatalogController.blacklight_config)
    [ [ found, 1 ], [ none, 0 ] ].each do |response, count|
      with_controller_class(CatalogController) do
        with_request_url("/catalog?q=art&f[collection_ssim][]=Grainger+Museum+Collection") do
          vc_test_controller.instance_variable_set(:@response, response)
          vc_test_controller.action_name = "index" # a results page
          render_inline(NexusCcs::SearchBannerComponent.new(blacklight_config: CatalogController.blacklight_config))
        end
      end
      assert_selector "section.search-banner + section.applied-params-band #appliedParams .filter-collection_ssim", count: count
    end
  end

  test "no band when no filter is applied: words alone, or only the Digital asset switch" do
    found = Blacklight::Solr::Response.new({ "response" => { "numFound" => 12, "start" => 0, "docs" => [ { "id" => "r1" } ] } }, {}, blacklight_config: CatalogController.blacklight_config)
    [ "/catalog?q=art", "/catalog?q=art&f[has_digital_asset][]=with" ].each do |url|
      with_controller_class(CatalogController) do
        with_request_url(url) do
          vc_test_controller.instance_variable_set(:@response, found)
          vc_test_controller.action_name = "index"
          render_inline(NexusCcs::SearchBannerComponent.new(blacklight_config: CatalogController.blacklight_config))
        end
      end
      assert_no_selector ".applied-params-band", visible: :all
    end
  end
end
