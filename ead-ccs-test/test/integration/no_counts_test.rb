# frozen_string_literal: true

require "test_helper"

# The site owner's standing rule (docs/decisions-2027.md): no counts of records anywhere on the site, only names and pictures.
# Allowed: the search results page's total and its filter counts, and the visitor's own counts (saved records, lists, selections).
# (Both branches wrote this test; it is one now.) Each page below is a browse or explore page, so none may show a number of records, results, categories or places.
class NoCountsTest < ActionDispatch::IntegrationTest
  # A bracketed number is a count, except four bare digits: the site writes a count of a thousand or more with a comma ("(1,776)"),
  # so "(1776)" is a year, as in a story's title ("Life imitates art: The Three Graces (1776)")
  COUNT = /\b\d[\d,]*\s+(?:records?|results?|items?|categories|places|collections|objects?)\b|\((?!\d{4}\))\d[\d,]*\)/

  PAGES = %w[/ /browse /browse/collections /browse/makers /browse/places /browse/time /browse/colours /browse/stories].freeze

  # The visible text of the page, without the parts that may count (the visitor's own saved bar and selections) and without
  # record cards, whose titles are the records' own ("Unused certificates (3)"), and story summaries and texts, which are the
  # publisher's own words ("The CSIRAC Computer collection consists of over 300 objects", Museums Victoria; a note citing
  # "Musicology Australia. 2011; 33 (1)"): the site counts nothing there
  def visible_text
    page = Nokogiri::HTML(response.body)
    page.css("script, style, template, .saved-bar, .selection-stepper, [hidden], [data-document-id], .object-card, .story-card__summary, " \
             ".story__text")
        .each(&:remove)
    page.at("body")&.text.to_s.squish
  end

  test "the header's Search collections menu shows no counts, on every page" do
    get "/"
    menu = css_select(".site-nav__panel, .site-nav").map(&:text).join(" ").squish
    assert_no_match(/\d[\d,]{2,}/, menu, "the header menu shows a number of records")
  end

  test "browse and explore pages show names and pictures, never a number of records" do
    needs_solr
    PAGES.each do |path|
      get path
      next unless response.successful?

      found = visible_text.scan(COUNT).first
      assert_nil found, "#{path} shows a count: #{found.inspect}"
    end
  end

  # Entity, collection, category, period and story pages, reached from the hubs as a visitor would
  test "the pages the hubs lead to show no counts either" do
    needs_solr
    details = %w[/browse /browse/collections /browse/makers /browse/time /browse/stories].flat_map do |hub|
      get hub
      next [] unless response.successful?

      css_select("main a[href]").map { |link| link["href"] }.grep(%r{\A/browse/[a-z-]+/[^/?#]+\z}).first(3)
    end
    skip "no detail pages in this index" if details.empty?

    details.uniq.each do |path|
      get path
      next unless response.successful?

      found = visible_text.scan(COUNT).first
      assert_nil found, "#{path} shows a count: #{found.inspect}"
    end
  end

  # The Browse views, from a list given through the cache (as BrowsePagesTest does), so they run without an index
  def with_named_collections
    cache = Rails.cache
    Rails.cache = ActiveSupport::Cache::MemoryStore.new
    Rails.cache.write(SuppressedRecord.cache_key("browse_hubs/v1/named-collections"), [ [ "Lyre Gift", 120 ], [ "Harp Gift", 40 ] ], expires_in: 1.day)
    Rails.cache.write(SuppressedRecord.cache_key("browse_cards/v5/named-collections/wall/v2"),
                      [ { "label" => "Lyre Gift", "count" => 100, "total" => 120, "image" => { "id" => "r1", "title" => "A lyre", "path" => "https://unimelbourne.widen.net/content/x/jpeg/a.jpeg", "width" => nil, "height" => nil } } ],
                      expires_in: 1.day)
    yield
  ensure
    Rails.cache = cache
  end

  def seen_text = Nokogiri::HTML(response.body).css("main").map(&:text).join(" ").squish

  [ "/browse/named-collections", "/browse/named-collections?view=az", "/browse/named-collections?filter=ly" ].each do |path|
    test "#{path} shows no count" do
      with_named_collections { get path }
      assert_response :success
      assert_no_match COUNT, seen_text
    end
  end
end
