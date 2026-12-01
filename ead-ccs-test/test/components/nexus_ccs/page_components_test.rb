require "test_helper"

class PageComponentsTest < ViewComponent::TestCase
  # One breadcrumb on every page (NexusCcs::BreadcrumbComponent): the content pages use the one the search and record pages do
  test "the breadcrumb links every item but the last, and on a phone is one link back to the parent page" do
    render_inline(NexusCcs::BreadcrumbComponent.new(items: [ [ "Help and support", "/help" ], [ "Privacy", nil ] ]))

    assert_selector "nav.breadcrumb-bar ol.breadcrumb-bar__trail li.breadcrumb-bar__item", count: 3
    assert_selector "li > span[aria-current=page]", text: "Privacy"
    assert_no_selector "li[aria-current]"
    assert_no_selector ".breadcrumb-bar a[title]"
    assert_selector "a.breadcrumb-bar__home[aria-label]"
    assert_selector "li a[href='/help']:not([title])"
    assert_selector "a.breadcrumb-bar__back[href='/help']", text: "Help and support"
    assert_selector ".breadcrumb-strip > nav.breadcrumb-bar + a.site-nav__saved[href='/bookmarks']", text: /0\s+saved records/
  end

  test "the banner has the page heading and its description" do
    render_inline(NexusCcs::PageBannerComponent.new(title: "Browse collections", description: "Five collections."))

    assert_selector "section.page-banner h1.page-banner__heading", text: "Browse collections"
    assert_selector "p.page-banner__desc", text: "Five collections."
  end

  test "a pathfinder card opens an external page in a new tab and says so" do
    render_inline(NexusCcs::PathfinderItemComponent.new(href: "https://example.org", title: "Museum website", summary: "Hours.", external: true))

    assert_selector "div.pathfinder a.pathfinder__link[target=_blank][rel=noopener][href='https://example.org']"
    assert_selector "h3.pathfinder__title .sr-only", text: "(opens in a new tab)"
  end

  test "an internal pathfinder card has no new tab and the search card is the inverse tile" do
    render_inline(NexusCcs::PathfinderItemComponent.new(href: "/catalog", title: "Search", summary: "All.", search: true))

    assert_selector "li.ct-listing__item--search .pathfinder.pathfinder--inverse a[href='/catalog']:not([target])"
    assert_no_selector ".sr-only"
  end

  test "every other pathfinder card can take the alternate background" do
    render_inline(NexusCcs::PathfinderItemComponent.new(href: "/help", title: "Help", summary: "Guidance.", alt: true))

    assert_selector "div.pathfinder.pathfinder--alt h3.pathfinder__title", text: "Help"
    assert_selector "p.pathfinder__summary", text: "Guidance."
  end
end
