require "application_system_test_case"

# The record page without its zoom viewer (CCS-57, removed 3 Dec 2026) or Compare (CCS-58, removed 4 Dec 2026). Against the Solr core's records:
# emu-407750 is :open with two images.
class MediaViewerTest < ApplicationSystemTestCase
  MULTI = "emu-407750"

  setup do
    needs_solr
    page.driver.set_cookie("country_acknowledged", "1")
  end

  test "the record page has no zoom viewer: no Zoom and pan button, and OpenSeadragon is never loaded" do
    visit "/catalog/#{MULTI}"

    assert_selector ".digital-assets__image", visible: true
    assert_no_button "Zoom and pan"
    assert_no_selector ".deep-zoom, .openseadragon-canvas", visible: :all
    all(".digital-assets__other").last.click # another image still shows in its place (every image is a thumbnail, the first one too)
    assert_match(/image 2 of 2/, find(".digital-assets__image")["alt"])
  end

  test "an open record with several images offers no Compare images or Add to compare" do
    visit "/catalog/#{MULTI}"

    assert_selector ".digital-assets__image", visible: true
    assert_no_link "Compare images", visible: :all
    assert_no_button "Add to compare", visible: :all
    assert_no_selector ".compare-actions", visible: :all
  end
end
