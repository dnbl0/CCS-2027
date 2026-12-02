require "test_helper"
require "view_component/test_helpers"
require "capybara/minitest"

# The "2026 | 2027" switch by the site title: the 2026 site (this app, at /) and the 2027 prototype (the CCS-2027 app, at /2027)
# link to each other's home page. Two links in a labelled nav; the site you are on is marked as current.
class SiteVersionSwitchComponentTest < ActiveSupport::TestCase
  include ViewComponent::TestHelpers
  include Capybara::Minitest::Assertions

  def page = Capybara::Node::Simple.new(rendered_content)

  test "two links, 2026 marked as the site you are on, 2027 to the prototype's home page" do
    render_inline(NexusCcs::SiteVersionSwitchComponent.new(current: "2026", url_2026: "/", url_2027: "/2027/"))

    assert_selector "nav.site-version[aria-label='Site version'] a", count: 2
    assert_selector "a[href='/'][aria-current='true']", text: "2026"
    assert_selector "a[href='/2027/']:not([aria-current])", text: "2027"
  end

  test "each link says which site it is, for a list of links read out of context (the year alone does not)" do
    render_inline(NexusCcs::SiteVersionSwitchComponent.new(current: "2026", url_2026: "/", url_2027: "/2027/"))

    assert_equal [ "2026 site", "2027 prototype" ], page.all("a").map { |link| link.text.squish }
    assert_selector "a .visually-hidden", text: "site"
    assert_selector "a .visually-hidden", text: "prototype"
  end

  test "the divider is drawn, not a | character a screen reader would read out" do
    render_inline(NexusCcs::SiteVersionSwitchComponent.new(current: "2027", url_2026: "/", url_2027: "/2027/"))

    assert_no_match(/\|/, page.text)
    assert_selector "a[href='/2027/'][aria-current='true']", text: "2027"
  end

  test "nothing is rendered without the other site's address" do
    render_inline(NexusCcs::SiteVersionSwitchComponent.new(current: "2026", url_2026: "/", url_2027: nil))

    assert_no_selector "nav"
  end
end
