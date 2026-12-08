# frozen_string_literal: true

require "test_helper"
require_relative "../support/outages"

# Stories under Browse (after the National Gallery of Art's Stories), with the stories about collection objects read on this site
# rather than on the website that first published them. Solr is not needed: the cards and pages keep their own text and pictures
# when the index cannot answer.
class StoriesPagesTest < ActionDispatch::IntegrationTest
  include Outages

  setup { Outages::SolrDown.active = true }
  teardown { Outages::SolrDown.active = false }

  test "the stories page: the newest story as the feature, then cards with their category, each opening the story here" do
    get "/browse/stories"

    assert_response :success
    assert_select "#featured .story-card--feature", count: 1
    assert_select "#stories .story-card h3.story-card__title a.story-card__link", count: Stories::Listing::PER
    assert_select ".story-card__kind", text: "Grainger Museum" # undated stories, such as Museums Victoria's, come after the dated ones
    assert_select ".story-card__date", text: /\A[A-Z][a-z]+ \d{4}\z/ # a story first published elsewhere: its month
    assert_select ".story-card__link[href^='http']", count: 0, message: "every story opens on this site"
    assert_select ".story-card__media img[alt='']"
    assert_select ".story-card__link[href='/browse/stories/example-story']", count: 0 # a draft is not listed
  end

  test "a Museums Victoria story is read here in full, credited, with its licence" do
    get "/browse/stories/csirac-collection"

    assert_response :success
    assert_select "h1", "CSIRAC Collection"
    assert_select ".story__head .story-card__kind", "Museums Victoria"
    assert_select ".story__byline", text: /By Mr David Demant/
    assert_select ".story__text", text: /first stored memory digital electronic computer in Australia/
    assert_select ".story__lead img[src^='https://collections.museumsvictoria.com.au/']"
    assert_select ".story__source a[href='https://collections.museumsvictoria.com.au/articles/3145']", text: "Museums Victoria"
    assert_select ".story__source a[href='https://creativecommons.org/licenses/by/4.0']", text: "CC BY"
    assert_select ".story__text script", count: 0
  end

  test "a Grainger Museum story is here as its summary, dated by its month, with a link to the full text on the museum's site" do
    get "/browse/stories/bridgeport-presentation-baton"

    assert_response :success
    assert_select "h1", "Bridgeport Presentation Baton"
    assert_select ".story__byline time", text: /\A[A-Z][a-z]+ \d{4}\z/
    assert_select ".story__more a[href^='https://grainger.unimelb.edu.au/']", text: "Read the full story on the Grainger Museum website"
    assert_select ".story__source", text: /first published by Grainger Museum/
  end

  test "a story from the record-story map is read here in full (Dean, 7 Dec 2026): its author, its text and notes, and where it was first published" do
    get "/browse/stories/joseph-brown-chris-mcauliffe"

    assert_response :success
    assert_select "h1", "Joseph Brown (Chris McAuliffe)"
    assert_select ".story__byline", text: /Chris McAuliffe/
    assert_select ".story__text p", minimum: 5
    assert_select ".story__text ul li", text: /Bush verandah no\. 2/
    assert_select ".story__text h2", text: "Notes"
    assert_select ".story__more", { count: 0 }, "no link away to read the rest"
    assert_select ".story__source a[href$='.pdf']", text: "University of Melbourne Collections magazine (PDF)"

    get "/browse/stories/thousands-of-sea-miles-and-water-as-metaphor"

    assert_select ".story__text p", minimum: 3
    assert_select ".story__more", count: 0
  end

  test "the stories page lists the record-story map's stories too (Dean, 7 Dec 2026), twelve to a page with Blacklight's page links" do
    get "/browse/stories", params: { q: "Joseph Brown" }

    assert_select ".story-card__link[href='/browse/stories/joseph-brown-chris-mcauliffe']", text: "Joseph Brown (Chris McAuliffe)"

    get "/browse/stories"

    assert_select "nav.browse-pager[aria-label='Pages of stories'] ul.pagination a[href*='page=2']"
  end

  test "searching the stories: a labelled box keeps the words, says how many match, and leaves out the feature and themes" do
    get "/browse/stories", params: { q: "baton" }

    assert_response :success
    assert_select "form.stories-search[role=search][aria-labelledby=stories-q-label][action='/browse/stories'] label#stories-q-label[for=stories-q]", text: "Search stories"
    assert_select "input#stories-q[name=q][value=baton]"
    assert_select ".stories-results__count", text: /\A1 story\b/
    assert_select ".story-card__link", text: "Bridgeport Presentation Baton"
    assert_select "#featured", count: 0
    assert_select "#themes", count: 0
  end

  test "narrowing by where a story is from: each site with its count, the chosen one marked, only its stories listed" do
    get "/browse/stories", params: { from: "museums-victoria" }

    assert_response :success
    assert_select ".stories-filter a[aria-current=page]", text: /Museums Victoria/
    assert_select ".stories-filter a[href='/browse/stories']", text: /All stories/
    assert_select ".stories-filter a", text: /Grainger Museum\s+\d+\s+stories/ # the count says what it counts, to a screen reader
    assert_select ".story-card__kind", text: "Grainger Museum", count: 0
    assert_select ".story-card__kind", text: "Museums Victoria", minimum: 1
  end

  test "no story matches: it says so and offers every story" do
    get "/browse/stories", params: { q: "zzzzqqq" }

    assert_response :success
    assert_select ".stories-results__empty", text: /No stories match/
    assert_select ".stories-results__empty a[href='/browse/stories']", text: "Show all stories"
    assert_select ".story-card", count: 0

    get "/browse/stories", params: { page: 99 }

    assert_select ".stories-results__empty", text: /No stories match/
    assert_select ".stories-results__empty a[href='/browse/stories']", text: "Show all stories"
  end

  test "approved themes follow the stories on every page of the whole list, not on a narrowed one; placeholders never" do
    approved = Themes.all.reject(&:placeholder?)

    get "/browse/stories", params: { page: 2 }

    assert_select "#featured", count: 0
    assert_select "#themes", count: approved.any? ? 1 : 0 # every theme in config/themes.yml is still a placeholder (decision 27)

    get "/browse/stories", params: { from: "grainger-museum" }

    assert_select "#themes", count: 0
  end

  test "You may also like: other stories as the Stories page draws them, with where each is from" do
    get "/browse/stories/csirac-collection"

    assert_select ".story__also .story-card__kind", text: "Museums Victoria", minimum: 1
    assert_select ".story__also .story-card__kind", text: "Story", count: 0
  end

  test "Stories is in the header's menu and the footer, marked as the current page on the stories pages" do
    get "/browse/stories"

    assert_select "header .site-nav a[href='/browse/stories'][aria-current=page]", text: "Stories"
    assert_select "footer a[href='/browse/stories']", text: "Stories"

    get "/browse/stories/csirac-collection"

    assert_select "header .site-nav a[href='/browse/stories'][aria-current=page]", text: "Stories"

    get "/help"

    assert_select "header .site-nav a[href='/browse/stories']", text: "Stories"
    assert_select "header .site-nav a[href='/browse/stories'][aria-current]", count: 0
  end

  test "a story read here in full says how long it takes to read" do
    get "/browse/stories/csirac-collection"

    assert_select ".story__byline", text: /\d+ min read/
  end

  test "the old addresses still work: /stories and a story's old address lead to their place under Browse" do
    get "/stories"
    assert_redirected_to "/browse/stories"
    get "/stories/csirac-collection"
    assert_response :redirect
    assert_match %r{/browse/stories/csirac-collection\z}, response.location
  end

  test "a story card says what the story is about: its summary, else its first sentences" do
    get "/browse/stories", params: { q: "Joseph Brown" }

    card = css_select(".story-card").find { |c| c.at_css(".story-card__link")&.text == "Joseph Brown (Chris McAuliffe)" }
    assert card, "the Joseph Brown story is listed"
    assert_operator card.at_css(".story-card__summary")&.text.to_s.length, :>, 20
  end

  test "themes still marked as placeholders are not listed on the Stories page (decision 27)" do
    get "/browse/stories"

    assert_select ".story-card__link", text: /\(placeholder\)/, count: 0
  end

  test "the Stories page starts with its stories: a short band without a picture, no jump bar, short site names (plan step 2)" do
    get "/browse/stories"

    assert_select ".stories-jump", count: 0
    assert_select ".stories-filter a", text: /\ACollections magazine\s/
    assert_select ".stories-filter a", text: /University of Melbourne Collections magazine/, count: 0
    assert_select ".story-card--text .story-card__summary", minimum: 1 # a text card keeps its summary where a picture would be
  end

  test "the stories can be sorted newest first or A to Z, keeping the words and the site (plan step 3)" do
    get "/browse/stories", params: { q: "Grainger", from: "grainger-museum" }

    assert_select ".stories-sort a[aria-current=page]", text: "Newest first"
    assert_select ".stories-sort a[href*='sort=title'][href*='from=grainger-museum'][href*='q=Grainger']", text: "A–Z"

    get "/browse/stories", params: { sort: "title", q: "Grainger" }

    assert_select ".stories-sort a[aria-current=page]", text: "A–Z"
    titles = css_select("#stories .story-card__link").map(&:text)
    assert_equal titles.sort_by(&:downcase), titles
  end
end
