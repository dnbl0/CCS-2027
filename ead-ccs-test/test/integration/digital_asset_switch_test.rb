require "test_helper"
require_relative "../support/canned_search"

# The "With a digital asset" switch at the top of the results (CCS-Static, 1 Dec 2026): a setting beside sort, not a filter.
# Solr is stood in for, so the CI job without a core runs these.
class DigitalAssetSwitchIntegrationTest < ActionDispatch::IntegrationTest
  include CannedSearch

  DOC = { "id" => "emu-1", "title_tsim" => [ "Bird" ] }.freeze

  def search(params = nil, total: 5, **given)
    params ||= given
    with_seeded_menu_cache do
      with_canned_search(canned_response(Array.new([ total, 5 ].min) { |n| DOC.merge("id" => "emu-#{n}") }, total: total)) do
        get "/catalog", params: params
      end
    end
    assert_response :success
  end

  def switch_form_params
    form = css_select(".asset-switch form").first
    form.css("input[type=hidden]").to_h { |input| [ input["name"], input["value"] ] }
  end

  test "on by default, before sort, and not a pill, a sidebar filter or a counted filter" do
    search(q: "skull", search_field: "all_fields", f: { has_digital_asset: [ "with" ], collection_ssim: [ "Grainger Museum" ] })

    assert_select "#sortAndPerPage .search-widgets > .asset-switch + .sort-dropdown"
    assert_select "button#digital-asset-switch[role=switch][aria-checked=true]", text: "With a digital asset"
    assert_select "#digital-asset-switch-hint.visually-hidden"
    # the filters are in their own band under the banner (#appliedParams), the switch is not one of them
    assert_select ".applied-params-band #appliedParams .filter-has_digital_asset", count: 0
    assert_select ".applied-params-band #appliedParams .filter-collection_ssim"
    assert_select "#sortAndPerPage #appliedParams", count: 0
    assert_select "#facet-has_digital_asset", count: 0
    assert_select ".filter-sidebar__heading", text: "Search filters (1)"
  end

  test "pressing it sends the same search with the switch off, the other filters kept" do
    search(q: "skull", search_field: "all_fields", f: { has_digital_asset: [ "with" ], collection_ssim: [ "Grainger Museum" ] })

    params = switch_form_params
    assert_equal "1", params["any_assets"]
    assert_equal "Grainger Museum", params["f[collection_ssim][]"]
    assert_nil params["f[has_digital_asset][]"]
  end

  test "off, it shows so, and pressing it turns it back on" do
    search(q: "skull", search_field: "all_fields", any_assets: "1")

    assert_select "button#digital-asset-switch[aria-checked=false]"
    params = switch_form_params
    assert_equal "with", params["f[has_digital_asset][]"]
    assert_nil params["any_assets"]
  end

  test "Clear filters leaves the switch as it was" do
    search(q: "skull", search_field: "all_fields", f: { has_digital_asset: [ "with" ], collection_ssim: [ "Grainger Museum" ] })
    on = Rack::Utils.parse_nested_query(URI(css_select("a.filter-sidebar__clear").first["href"]).query)
    assert_equal({ "has_digital_asset" => [ "with" ] }, on["f"])

    search(q: "skull", search_field: "all_fields", any_assets: "1", f: { collection_ssim: [ "Grainger Museum" ] })
    off = Rack::Utils.parse_nested_query(URI(css_select("a.filter-sidebar__clear").first["href"]).query)
    assert_nil off["f"]
    assert_equal "1", off["any_assets"]
  end

  test "an empty page has no toolbar, so the filter is a pill there, showing only its value" do
    search({ q: "zzzqx", search_field: "all_fields", f: { has_digital_asset: [ "with" ] } }, total: 0)

    assert_select ".asset-switch", count: 0
    assert_select ".no-results__filters .filter-has_digital_asset .filter-value", text: "With a digital asset"
  end
end
