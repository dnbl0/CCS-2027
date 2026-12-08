# frozen_string_literal: true

require "test_helper"

# The Stories page's list (Stories::Listing): every listed story, newest first, narrowed by words and by the site it is from, twelve
# to a page; the newest story is the feature on the first page when nothing narrows the list.
class StoriesListingTest < ActiveSupport::TestCase
  def story(title, site:, date: nil, summary: "", body: "")
    Stories::Story.new(slug: title.downcase.gsub(/[^a-z0-9]+/, "-"), title: title, summary: summary, hero: nil,
                       author: nil, date: date, body: body, category: site, image: nil, source: nil, records: [], html: true, draft: false)
  end

  def stories
    [ story("Hats off to Grainger", site: "Grainger Museum", date: Date.new(2024, 6, 1), summary: "Sixty-eight hats."),
      story("CSIRAC Collection", site: "Museums Victoria", date: Date.new(2023, 1, 1), body: "<p>The first computer in Australia.</p>"),
      story("Melba sings", site: "Grainger Museum", date: Date.new(2022, 1, 1)),
      story("Thousands of sea miles", site: "Archives and Special Collections") ]
  end

  test "with nothing to narrow it: the newest story is the feature and the rest follow, newest first" do
    listing = Stories::Listing.new(stories)

    assert_equal "Hats off to Grainger", listing.featured.title
    assert_equal [ "CSIRAC Collection", "Melba sings", "Thousands of sea miles" ], listing.page.map(&:title)
    assert_equal 4, listing.total
    assert_not listing.narrowed?
  end

  test "the feature is the newest story with a picture and a summary of its own; a bare one stays in the list" do
    picture = Stories::Image.new(url: "https://example.org/a.jpg", alt: "", caption: "", credit: "")
    bare = story("From the Collection July 2019", site: "Grainger Museum", date: Date.new(2025, 7, 1))
    pictured = story("Hats off to Grainger", site: "Grainger Museum", date: Date.new(2024, 6, 1), summary: "Sixty-eight hats.").with(image: picture)
    listing = Stories::Listing.new([ bare, pictured ])

    assert_equal "Hats off to Grainger", listing.featured.title
    assert_equal [ "From the Collection July 2019" ], listing.page.map(&:title)
  end

  test "the feature is the newest story whose picture may really be shown (the picture rule is given to the listing)" do
    picture = Stories::Image.new(url: "https://example.org/a.jpg", alt: "", caption: "", credit: "")
    withheld = story("Melba sings", site: "Grainger Museum", date: Date.new(2025, 1, 1), summary: "Two concerts.").with(image: picture)
    shown = story("Hats off to Grainger", site: "Grainger Museum", date: Date.new(2024, 1, 1), summary: "Hats.").with(image: picture)
    listing = Stories::Listing.new([ withheld, shown ], picture: ->(candidate) { candidate.title != "Melba sings" })

    assert_equal "Hats off to Grainger", listing.featured.title
    assert_equal [ "Melba sings" ], listing.page.map(&:title)
  end

  test "the sites the stories are from, with how many each, most first, to narrow the list by" do
    sites = Stories::Listing.new(stories).sites

    assert_equal [ [ "Grainger Museum", 2 ], [ "Archives and Special Collections", 1 ], [ "Museums Victoria", 1 ] ], sites.map { |site| [ site.name, site.count ] }
    assert_equal "grainger-museum", sites.first.slug
  end

  test "one site: only its stories, and no feature" do
    listing = Stories::Listing.new(stories, site: "grainger-museum")

    assert_nil listing.featured
    assert_equal [ "Hats off to Grainger", "Melba sings" ], listing.page.map(&:title)
    assert listing.narrowed?
    assert_equal "Grainger Museum", listing.site&.name
  end

  test "words: every word must be in the story's title, summary, site or text" do
    assert_equal [ "CSIRAC Collection" ], Stories::Listing.new(stories, query: "first COMPUTER").page.map(&:title)
    assert_equal [ "Hats off to Grainger" ], Stories::Listing.new(stories, query: "hats sixty-eight").page.map(&:title)
    assert_empty Stories::Listing.new(stories, query: "hats computer").page
  end

  test "an unknown site narrows to nothing rather than showing everything" do
    listing = Stories::Listing.new(stories, site: "nowhere")

    assert_empty listing.page
    assert_equal 0, listing.total
  end

  test "twelve to a page after the feature, and a page past the end is empty" do
    many = (1..30).map { |n| story("Story #{n}", site: "Grainger Museum", date: Date.new(2020, 1, 1) - n) }

    first = Stories::Listing.new(many)
    assert_equal 12, first.page.size
    assert_equal "Story 2", first.page.first.title
    assert_equal 3, first.page.total_pages

    third = Stories::Listing.new(many, page: "3")
    assert_equal [ "Story 26", "Story 27", "Story 28", "Story 29", "Story 30" ], third.page.map(&:title)
    assert_nil third.featured
    assert_empty Stories::Listing.new(many, page: "9").page
  end

  test "sorted A to Z when asked, newest first otherwise, and an unknown sort is newest first" do
    assert_equal [ "CSIRAC Collection", "Hats off to Grainger", "Melba sings", "Thousands of sea miles" ],
                 Stories::Listing.new(stories, sort: "title").page.map(&:title)
    assert_equal "title", Stories::Listing.new(stories, sort: "title").sort
    assert_equal "newest", Stories::Listing.new(stories, sort: "bogus").sort
    assert_equal "Hats off to Grainger", Stories::Listing.new(stories).featured.title
  end
end
