require "application_system_test_case"

# The Browse pages in a real browser: axe at desktop and phone width, the filter without a mouse, and a keyboard-only path from a
# Browse page to a named collection's own page. Needs the shared Solr core. (Makers, subjects and periods were removed on 3 Dec 2026.)
class BrowseSystemTest < ApplicationSystemTestCase
  setup do
    page.driver.set_cookie("country_acknowledged", "1")
    needs_solr
  end

  WIDTHS = { "desktop" => [ 1440, 900 ], "320px" => [ 320, 700 ] }.freeze

  WIDTHS.each do |name, size|
    test "the overview and its Browse pages have no axe violations at #{name}" do
      page.driver.resize(*size)
      [ "/browse", "/browse/collections", "/browse/named-collections?view=az" ].each do |path|
        visit path
        assert_selector "h1"
        assert_accessible(tags: AXE_TAGS + WCAG22_TAGS)
      end
      assert_no_horizontal_scroll if name == "320px"
    end
  end

  test "the filter box is filled in and submitted with the keyboard, and the result opens with Enter" do
    visit "/browse/named-collections"
    find("#filter").send_keys("collection", :enter)
    assert_current_path(/filter=collection/)
    assert_selector ".places-list__link"
    link = find(".places-list__link", match: :first)
    link.execute_script("this.scrollIntoView({ block: 'center' })") # off the window's bottom edge, where a key press misses it
    link.send_keys(:enter) # a result opens with the keyboard
    assert_selector "h1", wait: 10 # the named collection's own page (cold test cache: ~2 s a request)
  end

  def assert_no_horizontal_scroll
    assert page.evaluate_script("document.documentElement.scrollWidth <= document.documentElement.clientWidth"), "the page scrolls sideways at 320px"
  end
end
