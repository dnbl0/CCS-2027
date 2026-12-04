require "application_system_test_case"

# CCS-227 (sensitive assets) and CCS-163 (metadata CSV) in a real browser, with axe over each state; and no bulk download (CCS-167 removed).
class SensitivityExportDownloadTest < ApplicationSystemTestCase
  OPEN = "emu-9044"

  setup { page.driver.set_cookie("country_acknowledged", "1") }

  # Makes OPEN sensitive for the block (the server runs in this process). Minitest 6 has no stub.
  def sensitive
    original = Sensitivity.method(:sensitive?)
    Sensitivity.define_singleton_method(:sensitive?) { |document| document.id == OPEN }
    yield
  ensure
    Sensitivity.define_singleton_method(:sensitive?, original)
  end

  def focused_text = page.evaluate_script("document.activeElement.textContent").to_s.squish

  test "a sensitive record asks first: no image, two buttons, accessible; View this record shows it and focus lands on the notice" do
    sensitive do
      visit solr_document_path(OPEN)

      assert_selector ".sensitivity-gate--ask", text: "This record may contain sensitive material"
      assert_no_selector ".digital-assets img"
      assert_selector "button", text: "View this record"
      assert_selector "button", text: "Do not view"
      assert_accessible

      click_button "View this record"
      assert_selector ".digital-assets img.digital-assets__image"
      assert_selector ".sensitivity-gate--viewing"
      assert_match(/You chose to view it/, focused_text)
      assert_accessible

      click_button "Hide this record"
      assert_selector ".sensitivity-gate--declined"
      assert_no_selector ".digital-assets img"
      assert_match(/You chose not to view this record/, focused_text)
      assert_accessible
    end
  end

  test "Do not view keeps the image hidden, and the keyboard can reach and press the buttons" do
    sensitive do
      visit solr_document_path(OPEN)
      click_button "Do not view"

      assert_selector ".sensitivity-gate--declined"
      assert_no_selector ".digital-assets img"
      page.find("button", text: "View this record").execute_script("this.focus()")
      page.driver.browser.keyboard.type(:Enter)
      assert_selector ".digital-assets img.digital-assets__image"
    end
  end

  test "an open record offers Download metadata (CSV) as a link, and the page has no axe violations" do
    visit solr_document_path(OPEN)

    assert_selector "a[href='/catalog/#{OPEN}/metadata']", text: "Download metadata (CSV)"
    assert_accessible
  end

  # Bulk download of digital assets (CCS-167) is gone: the site offers no downloads (Dean, 3 Dec 2026)
  test "the saved page offers no download of digital assets, and is accessible" do
    visit solr_document_path(OPEN)
    find(".record-summary__save .toggle-bookmark-label").click # the record's own Save (its Related records' cards have theirs)
    assert_selector ".record-summary__save .toggle-bookmark-label.checked"

    visit bookmarks_path
    assert_no_text "Download digital assets"
    assert_no_selector "form[action$='/downloads/review'], form[action$='/downloads']"
    assert_accessible
  end
end
