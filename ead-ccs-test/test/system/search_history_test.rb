require "application_system_test_case"

# The Search History page: each day's searches are a list; a search shows its term, when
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

  test "each search is a list item: its term, the time and the actions, and no filter pills" do
    make_searches

    assert_selector "ul.search-history li.search-history-item", count: 3
    assert_selector ".search-history-item time[datetime]", count: 3
    assert_no_selector ".search-history-item .applied-filter"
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

  test "a day's heading sticks below the sticky search strip, never under it" do
    make_searches
    page.driver.resize(1200, 420)
    visit "/search-history"
    # Scroll until the day's own list is longer than the window: the heading is stuck, and the sticky search strip is showing
    page.execute_script("document.documentElement.style.scrollBehavior = 'auto'") # the site scrolls smoothly: measure after the jump
    page.execute_script("window.scrollTo(0, document.querySelector('.search-history-day').offsetTop + 40)")
    assert_selector ".sticky-search.is-visible"
    wait_for_settled_page

    strip = page.evaluate_script("document.querySelector('.sticky-search').getBoundingClientRect().bottom")
    heading = page.evaluate_script("document.querySelector('.search-history-day__header').getBoundingClientRect().top")
    assert_operator heading, :>=, strip, "the day heading (top #{heading}px) is under the sticky search strip (bottom #{strip}px)"
  ensure
    page.driver.resize(1440, 900)
  end

  def make_many_searches(count)
    (1..count).each do |n|
      visit search_catalog_path(q: "term #{n}")
      assert_selector ".search-banner"
    end
    visit "/search-history"
  end

  test "a long day shows five searches and Show more reveals the rest, and Show fewer hides them again" do
    make_many_searches(8)

    assert_selector ".search-history-item", count: 5, visible: :visible
    assert_text "Show 3 more searches"
    assert_no_text "Show fewer searches"

    find("summary.search-history-more__summary").click

    assert_selector ".search-history-item", count: 8, visible: :visible
    assert_text "Show fewer searches"
    assert_no_text "Show 3 more searches"

    find("summary.search-history-more__summary").click

    assert_selector ".search-history-item", count: 5, visible: :visible
  end

  test "Show more works from the keyboard and the page has no axe violations open or closed" do
    make_many_searches(7)
    assert_accessible

    page.execute_script("document.querySelector('summary.search-history-more__summary').focus()")
    page.driver.browser.keyboard.type(:enter)
    assert_selector ".search-history-item", count: 7, visible: :visible
    assert_equal "true", page.evaluate_script("document.activeElement.classList.contains('search-history-more__summary')").to_s
    assert_accessible
  end

  test "the Show more button is at least 24px tall, and the revealed searches keep their actions in line" do
    make_many_searches(7)
    height = find("summary.search-history-more__summary").evaluate_script("this.getBoundingClientRect().height")
    assert_operator height, :>=, 24

    find("summary.search-history-more__summary").click
    lefts = page.all(".search-history-item .history-actions__group").map { |group| group.evaluate_script("this.getBoundingClientRect().left").round }
    assert_equal 1, lefts.uniq.size, "the actions do not line up: #{lefts}"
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
