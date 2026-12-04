require "test_helper"

# Compare images side by side (CCS-58) was removed from the 2027 site on 4 Dec 2026, on the owner's request (decision 22 in
# docs/decisions-2027.md; docs/removed-features-2027.md says how to bring it back). The record page's actions are checked in
# test/components/nexus_ccs/record_page_layout_test.rb.
class CompareRemovedTest < ActionDispatch::IntegrationTest
  test "the header's Saved menu has no Compare link" do
    get "/about"

    assert_response :success
    assert_select "a[href*='/compare']", count: 0
  end

  test "the comparison page and its actions are gone" do
    get "/compare"
    assert_response :not_found

    post "/compare/items", params: { id: "open-1" }
    assert_response :not_found
  end
end
