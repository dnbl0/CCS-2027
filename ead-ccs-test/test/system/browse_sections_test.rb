# frozen_string_literal: true

require "application_system_test_case"

# The /browse page in a real browser: a section for each approved way in (the collections and named collections, CCS-19; the other ways
# in were removed on 3 Dec 2026), then More ways in; axe (WCAG 2.2 AA), no sideways scroll. The lists are given to the page (the cache),
# so it does not depend on the index.
class BrowseSectionsSystemTest < ApplicationSystemTestCase
  setup do
    page.driver.set_cookie("country_acknowledged", "1")
    @cache = Rails.cache
    Rails.cache = ActiveSupport::Cache::MemoryStore.new
    Categories.all.each do |dimension|
      rows = (1..9).map do |number|
        { "value" => "#{dimension.slug} #{number}", "count" => 100 - number,
          "image" => { "id" => "#{dimension.slug}-#{number}", "title" => "A print", "path" => "/digital-assets/thumbs/0000_013_1_pf.jpg?#{dimension.slug}-#{number}", "width" => 400, "height" => 300 } }
      end
      Rails.cache.write(SuppressedRecord.cache_key("categories/v1/#{dimension.slug}"), rows, expires_in: 1.day)
    end
  end

  teardown { Rails.cache = @cache }

  test "on a desktop: no axe violations, the collections, the named collections and More ways in, no sideways scroll" do
    page.current_window.resize_to(1440, 900)
    visit "/browse"

    assert_selector "main section.home-section", count: 3
    assert_selector "section.browse-collections h2", text: "Collections"
    assert_selector "section.browse-named-collections h2", text: "Named collections"
    assert_no_selector ".browse-makers, .browse-places, .browse-periods, .browse-object-types"
    assert_accessible(tags: AXE_TAGS + WCAG22_TAGS)
    assert_not page.evaluate_script("document.documentElement.scrollWidth > window.innerWidth")
  end

  test "on a phone: no axe violations, no sideways scroll" do
    page.current_window.resize_to(390, 844)
    visit "/browse"

    assert_selector "section.browse-named-collections"
    assert_accessible(tags: AXE_TAGS + WCAG22_TAGS)
    assert_not page.evaluate_script("document.documentElement.scrollWidth > window.innerWidth")
  end

  test "a section's heading leads to every value of its way in" do
    visit "/browse"

    within ".browse-named-collections" do
      assert_selector "a.home-section__link[href='/browse/named-collections']"
    end
  end
end
