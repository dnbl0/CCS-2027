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
    assert_select "#stories .story-card h3.story-card__title a.story-card__link", minimum: 20
    assert_select ".story-card__kind", text: "Museums Victoria"
    assert_select ".story-card__kind", text: "Grainger Museum"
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

  test "a story from the record-story map is here with no summary of its own, linking to the full text, which says when it is a PDF" do
    get "/browse/stories/joseph-brown-chris-mcauliffe"

    assert_response :success
    assert_select "h1", "Joseph Brown (Chris McAuliffe)"
    assert_select ".story__text p", { text: "", count: 0 }, "no empty summary paragraph"
    assert_select ".story__more a[href$='.pdf']", text: "Read the full story on the University of Melbourne Collections magazine website (PDF)"
    assert_select ".story__source a[href$='.pdf']", text: "University of Melbourne Collections magazine (PDF)"

    get "/browse/stories/thousands-of-sea-miles-and-water-as-metaphor"

    assert_select ".story__more a", text: "Read the full story on the Archives and Special Collections website"
  end

  test "the stories page lists the curated stories, not the record-story map's" do
    get "/browse/stories"

    assert_select "a[href='/browse/stories/joseph-brown-chris-mcauliffe']", count: 0
  end

  test "the old addresses still work: /stories and a story's old address lead to their place under Browse" do
    get "/stories"
    assert_redirected_to "/browse/stories"
    get "/stories/csirac-collection"
    assert_response :redirect
    assert_match %r{/browse/stories/csirac-collection\z}, response.location
  end
end
