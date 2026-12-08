require "application_system_test_case"

# The Search History page: each day's searches are a list; a search shows its term, its filters (applied-filter pills), when
# it was made and its actions (Save, Share and Delete icon buttons with a tooltip). The tooltips follow WCAG 1.4.13: they show on hover and focus, stay while the pointer is on them,
# and go with Escape.
class SearchHistoryTest < ApplicationSystemTestCase
  setup { page.driver.set_cookie("country_acknowledged", "1") }

  def make_searches
    [ "skull", "violin and viola ensemble", "x" ].each do |term|
      visit search_catalog_path(q: term)
      assert_selector ".search-banner"
    end
    visit "/search-history"
    assert_selector ".search-history-item", count: 3
  end

  def left_edges(selector) = page.all(selector).map { |cell| cell.evaluate_script("this.getBoundingClientRect().left").round }

  def first_row_button(action) = first(".search-history-item").find("button[data-action-tooltip-text='#{action}']")

  test "each search is a list item: its term, its filters as pills, the time and the actions" do
    make_searches

    assert_selector "ul.search-history li.search-history-item", count: 3
    assert_selector ".search-history-item .filters .applied-filter .filter-value", text: /\Awith a digital asset\z/i, count: 3 # drawn in capitals
    assert_selector ".search-history-item time[datetime]", count: 3
    # Every pill shows only its value: the filter's name is in the page for screen readers but takes no room on screen
    widths = page.evaluate_script("[...document.querySelectorAll('.search-history .applied-filter .filter-name')].map((n) => n.getBoundingClientRect().width)")
    assert_equal 3, widths.size
    assert widths.all? { |width| width <= 1 }, "a filter's name shows on screen: #{widths}"
  end

  test "the day heading stays beside its searches on a wide screen and above them on a narrow one" do
    make_searches

    heading = page.evaluate_script("document.querySelector('.search-history-day__heading').getBoundingClientRect().right")
    list = page.evaluate_script("document.querySelector('.search-history-list').getBoundingClientRect().left")
    assert_operator heading, :<=, list, "the day heading overlaps its searches"

    page.driver.resize(390, 800)
    assert_selector ".search-history-day__heading"
    top = page.evaluate_script("document.querySelector('.search-history-day__header').getBoundingClientRect().bottom")
    list_top = page.evaluate_script("document.querySelector('.search-history-list').getBoundingClientRect().top")
    assert_operator top, :<=, list_top + 1, "the heading is not above its list on a phone"
  end

  test "a recent search term runs that search again, and a typed term runs a new one" do
    make_searches

    click_link "skull", class: "history-chip"
    assert_selector ".search-banner", text: /skull/i

    visit "/search-history"
    fill_in "Start a new search", with: "ceramics"
    click_button "Search"
    assert_selector ".search-banner", text: /ceramics/i # the term is in the search box (this test has no Solr, so no results to count)
  end

  test "each row has Save, Share and Delete icon buttons, at least 24px square, named for their search" do
    make_searches

    row = first(".search-history-item")
    { "Save" => "Save search: x", "Share" => "Share search: x", "Delete" => "Delete search: x" }.each do |action, name|
      button = row.find("button[data-action-tooltip-text='#{action}']")
      size = button.evaluate_script("(function(r){ return [r.width, r.height] })(this.getBoundingClientRect())")
      assert size.all? { |dimension| dimension >= 24 }, "#{action} target is #{size.inspect}"
      assert_equal name, button.text(:all).strip
      assert button.has_css?("svg[aria-hidden=true]", visible: :all)
    end
  end

  test "a tooltip names the action on hover, is linked to the button, and stays while the pointer is on it" do
    make_searches

    button = first_row_button("Save")
    button.hover
    assert_selector "[role=tooltip]", text: "Save"
    assert_equal find("[role=tooltip]")[:id], button[:"aria-describedby"]

    find("[role=tooltip]").hover # the pointer moves from the button onto the tooltip
    sleep 0.4 # longer than action_tooltip_controller.js's 150 ms hide delay: the tooltip must outlast it, so this waits on purpose
    assert_selector "[role=tooltip]", text: "Save"

    first("h1").hover
    assert_no_selector "[role=tooltip]"
  end

  test "a tooltip shows on keyboard focus and goes with Escape, leaving focus where it was" do
    make_searches

    # Focus Save, then press Tab to reach Share, as a keyboard user would (Share's own tooltip, so no show-during-hide on one tooltip)
    page.execute_script("document.querySelector('li.search-history-item button[data-action-tooltip-text=Save]').focus()")
    assert_selector "[role=tooltip]", text: "Save"
    page.driver.browser.keyboard.type(:tab)
    assert_selector "[role=tooltip]", text: "Share"

    page.driver.browser.keyboard.type(:escape)
    assert_no_selector "[role=tooltip]"
    assert_equal "Share", page.evaluate_script("document.activeElement.dataset.actionTooltipText")
  end

  test "Delete takes the search out of the history and says so" do
    make_searches

    first_row_button("Delete").click

    assert_selector ".search-history-item", count: 2
    assert_no_selector ".search-history .query", text: "x"
    assert_text "Search removed from your history."
  end

  test "Share tells screen readers the link was copied" do
    make_searches

    first_row_button("Share").click

    assert_selector "[role=status]", text: "Copied", visible: :all
  end

  test "the search history page has no axe violations, with a tooltip showing too" do
    make_searches
    assert_accessible

    first_row_button("Delete").hover
    assert_selector "[role=tooltip]", text: "Delete"
    wait_for_animations # the tooltip fades in: axe reads the colours once it has
    assert_accessible
  end

  test "the page is readable in a narrow window: the page does not scroll sideways" do
    make_searches
    page.driver.resize(320, 800)

    assert page.evaluate_script("document.documentElement.scrollWidth <= window.innerWidth"), "the page scrolls sideways"
  end
end
