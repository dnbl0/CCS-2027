require "application_system_test_case"

# The home page's Explore the collections section (NexusCcs::ExploreComponent) in a real browser, at a desktop and a phone width:
# axe (WCAG 2.2 AA), 44px targets, no sideways scroll, no cropped picture, the fluid mosaic, and no layout shift.
# The numbers are given to the section (the cache), so the page does not depend on what the shared index holds.
class HomeExploreSystemTest < ApplicationSystemTestCase
  PATH = "/digital-assets/thumbs/0000_013_1_pf.jpg"
  PHONE_HEIGHT = 844

  setup do
    page.driver.set_cookie("country_acknowledged", "1")
    @cache = Rails.cache
    Rails.cache = ActiveSupport::Cache::MemoryStore.new
    Rails.cache.write(BrowseMenu::CACHE_KEY, { BrowseMenu::WITH_IMAGES => 1 }, expires_in: 1.day)
  end

  teardown do
    Rails.cache = @cache
    page.current_window.resize_to(1400, 900)
  end

  def counts(with_image: false)
    image = { id: "emu-1", title: "A bronze lyre", path: PATH, width: 400, height: 300 }
    {
      "collections" => [ [ "University Art Collection", 14_537 ], [ "Medical History Museum", 13_979 ], [ "Grainger Museum Collection", 12_849 ],
                         [ "Henry Forman Atkinson Dental Museum", 5331 ], [ "Indigenous Collections", 1540 ], [ "Harry Brookes Allen Museum of Anatomy and Pathology", 1331 ] ],
      "images" => with_image ? { "University Art Collection" => image, "Indigenous Collections" => image } : {}
    }
  end

  def keep(counts) = Rails.cache.write(ExploreEntryPoints::CACHE_KEY, counts, expires_in: 1.day)

  # A card's title link covers the whole card (its ::after), so the card is its target, not the line of text
  def small_targets
    page.evaluate_script("[...document.querySelectorAll('main .home-section a, main .home-section summary')].filter(e => !e.matches('.explore-card__link, .object-card__link, .simple-listing__link, .stack__link, .cluster__link') && e.getAttribute('tabindex') !== '-1' && e.getBoundingClientRect().width > 0 && e.getBoundingClientRect().height < 44).map(e => e.textContent.trim())")
  end

  # No picture in the home sections is cropped: each is fitted (contain) or shown at its own shape. The University's listing of its
  # collections (simple-listing) is the exception by design: its own site fills each 16:10 frame, and the home page follows it.
  def cropped_pictures
    page.evaluate_script(<<~JS)
      [...document.querySelectorAll('main .home-section img:not(.simple-listing__img, .cluster__image)')].filter(img => {
        if (!img.naturalWidth || !img.getBoundingClientRect().width) return false
        if (getComputedStyle(img).objectFit !== 'cover') return false
        const r = img.getBoundingClientRect()
        return Math.abs(r.width / r.height - img.naturalWidth / img.naturalHeight) > 0.02
      }).map(img => img.src)
    JS
  end

  # The University's listing fills each frame with its picture, centred (background-size: cover on its own site): the pictures that
  # do not are listed
  def unfilled_listing_frames
    page.evaluate_script(<<~JS)
      [...document.querySelectorAll('section.explore img.simple-listing__img')].filter(img => {
        const style = getComputedStyle(img), r = img.getBoundingClientRect()
        return style.objectFit !== 'cover' || style.objectPosition !== '50% 50%' || Math.abs(r.width / r.height - 1.6) > 0.02
      }).map(img => img.src)
    JS
  end

  # No two tiles of a mosaic overlap, and none leaves a hole: each tile's top meets the tile above it in its lane, or the top
  def assert_no_overlaps
    overlaps = page.evaluate_script(<<~JS)
      [...document.querySelectorAll('main .mosaic-flow.is-ready')].flatMap(list => {
        const boxes = [...list.children].map(li => li.getBoundingClientRect()).filter(r => r.width)
        return boxes.flatMap((a, i) => boxes.slice(i + 1).filter(b => a.left < b.right - 1 && b.left < a.right - 1 && a.top < b.bottom - 1 && b.top < a.bottom - 1).map(() => list.getAttribute('aria-label')))
      })
    JS
    assert_empty overlaps, "tiles overlap"
  end

  def explore_boxes = page.evaluate_script("[...document.querySelectorAll('section.explore ul.simple-listing > li')].map(t => { const r = t.getBoundingClientRect(); return [Math.round(r.left), Math.round(r.top), Math.round(r.width), Math.round(r.height)] })")

  def sideways_scroll? = page.evaluate_script("document.documentElement.scrollWidth > document.documentElement.clientWidth")

  def layout_shift
    page.evaluate_async_script(<<~JS)
      var done = arguments[arguments.length - 1], total = 0;
      new PerformanceObserver(function (list) {
        list.getEntries().forEach(function (e) { if (!e.hadRecentInput) total += e.value });
      }).observe({ type: "layout-shift", buffered: true });
      setTimeout(function () { done(total) }, 700);
    JS
  end

  test "on a desktop: no axe violations (WCAG 2.2 AA), the collections as the University's listing four to a row, the last section" do
    keep(counts(with_image: true))
    page.current_window.resize_to(1440, 900)
    visit "/"

    assert_selector "section.explore ul.simple-listing > li.simple-listing__item", count: HomeCollections.museums.size
    assert_accessible(tags: AXE_TAGS + WCAG22_TAGS)
    assert_empty small_targets
    assert_not sideways_scroll?
    assert_empty cropped_pictures
    assert_empty unfilled_listing_frames, "each collection's picture fills its 16:10 frame, as on museumsandcollections.unimelb.edu.au"
    boxes = explore_boxes
    assert_equal 4, boxes.first(4).map(&:first).uniq.size, "four to a row"
    assert_equal 1, boxes.first(4).map { |box| box[1] }.uniq.size, "the first four share a row"
    assert_equal 1, boxes.map { |box| box[2] }.uniq.size, "every card the same width"
    assert_no_overlaps
    # Explore the collections is the page's last section (Dean, 3 Dec 2026); the site footer follows
    assert_equal "explore-title", page.evaluate_script("document.querySelector('main > section:last-of-type').getAttribute('aria-labelledby')")
    assert_no_selector ".home-ways, .explore-kinds, .home-places, .explore-periods, .look-closer, .home-on-this-day, .home-recent"
    assert_selector "footer.site-footer"
  end

  test "on a phone: no axe violations, 44px targets, no sideways scroll, one card to a row" do
    keep(counts(with_image: true))
    page.current_window.resize_to(390, PHONE_HEIGHT)
    visit "/"

    assert_selector "section.explore ul.simple-listing > li.simple-listing__item", count: HomeCollections.museums.size
    assert_accessible(tags: AXE_TAGS + WCAG22_TAGS)
    assert_empty small_targets
    assert_not sideways_scroll?
    assert_equal 1, explore_boxes.map(&:first).uniq.size, "every card starts at the left edge"
  end

  test "the whole card is the link: a click on a collection's picture lands on its title's link" do
    keep(counts(with_image: true))
    page.current_window.resize_to(1440, 900)
    visit "/"

    assert_selector "section.explore ul.simple-listing"
    hit = page.evaluate_script("(() => { const t = document.querySelector('section.explore li:nth-child(2) img'); t.scrollIntoView({ block: 'center' }); const r = t.getBoundingClientRect(); const e = document.elementFromPoint(r.left + r.width / 2, r.top + r.height / 2); return e && (e.closest('a') || {}).className })()")
    assert_equal "simple-listing__link", hit.to_s
  end

  test "the section causes no layout shift on desktop or phone, with or without pictures" do
    [ [ 1440, 900, false ], [ 390, PHONE_HEIGHT, false ], [ 1440, 900, true ] ].each do |width, height, with_image|
      keep(counts(with_image: with_image))
      page.current_window.resize_to(width, height)
      visit "/"
      assert_selector "section.explore"
      assert_operator layout_shift, :<=, 0.1, "Cumulative Layout Shift budget is 0.1 (#{width}px, image #{with_image})"
    end
  end
end
