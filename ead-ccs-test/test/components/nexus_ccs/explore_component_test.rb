# frozen_string_literal: true

require "test_helper"

class ExploreComponentTest < ViewComponent::TestCase
  def tile(label, count, tint) = ExploreEntryPoints::Tile.new(label: label, count: count, query: BrowseHubs.query("collection_ssim", label), image: nil, tint: tint)

  def overview = ExploreEntryPoints::Overview.new([ tile("University Art Collection", 14_537, 1), tile("Medical History Museum", 1, 2) ])

  # Which collections have records here (LandingHelper#landing_path_for reads Categories.values)
  def with_category_values(values)
    Categories.singleton_class.alias_method :__real_values, :values
    Categories.define_singleton_method(:values) { |_dimension| values.map { |value| { "value" => value } } }
    yield
  ensure
    Categories.singleton_class.alias_method :values, :__real_values
    Categories.singleton_class.remove_method :__real_values
  end

  test "only Explore the collections, with its See all link: the sections after it are gone (Dean, 3 Dec 2026)" do
    with_category_values([]) { render_inline NexusCcs::ExploreComponent.new(overview: overview) }

    assert_equal [ "Explore the collections" ], page.all("section.home-section h2").map(&:text)
    assert_selector "section.explore .home-section__head a.home-section__link[href='/browse/collections']", text: "See all collections"
    assert_no_selector "section.home-ways, section.explore-kinds, section.home-places, section.explore-periods, .look-closer"
  end

  test "the University of Melbourne Art Collection is one tile with its own picture, not its twelve collections" do
    with_category_values([]) { render_inline NexusCcs::ExploreComponent.new(overview: overview) }

    titles = page.all("section.explore ul.simple-listing--four > li.simple-listing__item h3").map(&:text)
    assert_equal HomeCollections.museums.map(&:title), titles
    assert_includes titles, "University of Melbourne Art Collection"
    assert_not_includes titles, "Gerard Herbst Poster Collection"
    assert_no_selector ".home-art-collection, section.explore h4"
    assert_selector "li.simple-listing__item img.simple-listing__img[alt=''][src*='university-art-collection']"
    assert_selector "section.explore li.simple-listing__item:first-child img.simple-listing__img[src*='museumsandcollections.unimelb.edu.au']"
  end

  test "every collection opens its records in the search filtered to it, with or without records here; none opens another site" do
    with_category_values([ "University Art Collection", "School of Chemistry Collection" ]) do
      render_inline NexusCcs::ExploreComponent.new(overview: overview)
    end

    chemistry = "/catalog?any_assets=1&f%5Bcollection_ssim%5D%5B%5D=School+of+Chemistry+Collection&search_field=all_fields"
    assert_selector "h3 a.simple-listing__link[href='#{chemistry}']:not([aria-describedby])", text: "School of Chemistry Collection"
    assert_selector "h3 a.simple-listing__link[href*='f%5Bcollection_ssim%5D%5B%5D=University+Art+Collection']", text: "University of Melbourne Art Collection"
    assert_no_selector "section.explore li a[href*='/browse/collections/']"
    assert_selector "h3 a.simple-listing__link[href*='f%5Bcollection_ssim%5D%5B%5D=Visual+Cultures+Resource+Centre']", text: "Visual Cultures Resource Centre"
    assert_selector "section.explore li a.simple-listing__link[href^='/catalog?']", count: HomeCollections.museums.size
    assert_no_selector "section.explore li a[href^='http'], .simple-listing__away"
  end

  test "Solr down and nothing kept: no section" do
    render_inline NexusCcs::ExploreComponent.new(overview: ExploreEntryPoints::Overview.new([]))

    assert_no_selector "section"
  end
end
