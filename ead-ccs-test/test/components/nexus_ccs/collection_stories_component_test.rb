# frozen_string_literal: true

require "test_helper"

# "Stories from our collection" on a record page (Dean, 7 Dec 2026): a section of its own on a light grey band, apart from Related
# records; up to four stories as text cards (no pictures), each a link to the story's page on this site, where it can be read in
# full; the list's layout follows how many there are, one to four. Drawn only when the record has a story; never a count.
class CollectionStoriesComponentTest < ViewComponent::TestCase
  def story(title: "Hardanger fiddle", image_url: "https://museum.example/i.jpg")
    CollectionStories::Story.from("title" => title, "url" => "https://museum.example/#{title.parameterize}", "image_url" => image_url,
                                  "summary" => "A Norwegian folk fiddle.", "site" => "Grainger Museum", "collection" => "Grainger Museum Collection",
                                  "accession_numbers" => [ "00.0099" ])
  end

  def stories(count) = Array.new(count) { |i| story(title: "Story #{('A'..'Z').to_a[i]}") }

  test "a section of its own, named by its h2 Stories from our collection" do
    render_inline NexusCcs::CollectionStoriesComponent.new(stories: [ story ])

    assert_selector "section.record-stories#collection-stories[aria-labelledby=collection-stories-heading]"
    assert_selector "section.record-stories h2#collection-stories-heading", exact_text: "Stories from our collection"
    assert_no_selector ".record-related"
  end

  test "each story is a card whose h3 headline links to its page on this site, in the same tab" do
    render_inline NexusCcs::CollectionStoriesComponent.new(stories: [ story, story(title: "Pin") ])

    assert_selector "article.collection-story h3 a[href='/browse/stories/hardanger-fiddle']", exact_text: "Hardanger fiddle"
    assert_selector "article.collection-story h3 a[href='/browse/stories/pin']", exact_text: "Pin"
    assert_no_selector "a[target]"
  end

  test "a card is the result card without media: the h3 title, the summary, and Article and the site as its lines" do
    render_inline NexusCcs::CollectionStoriesComponent.new(stories: [ story ])

    card = "article.result-card.collection-story"
    assert_selector "#{card} .result-card__content h3.document-title-heading a", exact_text: "Hardanger fiddle"
    assert_selector "#{card} p.collection-story__summary", exact_text: "A Norwegian folk fiddle."
    assert_selector "#{card} ul.result-card__lines li", exact_text: "Article"
    assert_selector "#{card} ul.result-card__lines li", exact_text: "Grainger Museum"
  end

  test "never a picture, even when the story has one" do
    render_inline NexusCcs::CollectionStoriesComponent.new(stories: [ story, story(title: "Pin") ])

    assert_no_selector "img"
    assert_no_selector ".result-card--media, .result-card__media, [data-controller='story-image']"
  end

  test "up to four stories, in the map's order" do
    render_inline NexusCcs::CollectionStoriesComponent.new(stories: stories(6))

    assert_selector "article.collection-story", count: 4
    assert_equal [ "Story A", "Story B", "Story C", "Story D" ], page.all("article.collection-story h3").map(&:text).map(&:strip)
  end

  test "the list says how many cards it holds, one to four, so its layout can follow" do
    { 1 => 1, 2 => 2, 3 => 3, 4 => 4, 5 => 4 }.each do |given, shown|
      render_inline NexusCcs::CollectionStoriesComponent.new(stories: stories(given))
      assert_selector "ul.collection-story-grid.collection-story-grid--#{shown} > li > article.collection-story", count: shown
    end
  end

  test "the wording comes from the locale file" do
    render_inline NexusCcs::CollectionStoriesComponent.new(stories: [ story ])

    assert_selector "h2", exact_text: I18n.t("nexus_ccs.collection_stories.heading")
    assert_selector "p.collection-stories__description", exact_text: I18n.t("nexus_ccs.collection_stories.description")
    assert_selector "ul.result-card__lines li", exact_text: I18n.t("nexus_ccs.collection_stories.kicker")
  end

  test "no stories, no section; and no count anywhere" do
    render_inline NexusCcs::CollectionStoriesComponent.new(stories: [])
    assert_no_selector "section"

    render_inline NexusCcs::CollectionStoriesComponent.new(stories: [ story, story(title: "Pin") ])
    assert_no_text(/\d/) # nothing in the section is a number: no "2 stories", no record count
  end

  def mapped_story
    CollectionStories::Story.from("title" => "Joseph Brown", "url" => "https://m.example/brown.pdf", "site" => "Collections magazine",
                                  "record_ids" => [ "emu_mc-5074" ], "body" => "<p>Joseph Brown gave 75 works. He was generous.</p>",
                                  "excerpts" => { "emu_mc-5074" => "Wes Walters (b. 1928) Tree, 1996, charcoal on paper" })
  end

  test "a story without a summary shows its first sentences, and quotes where it names this record (why it is here)" do
    render_inline NexusCcs::CollectionStoriesComponent.new(stories: [ mapped_story ], document: SolrDocument.new("id" => "emu_mc-5074"))

    assert_selector "article.collection-story p.collection-story__summary", exact_text: "Joseph Brown gave 75 works. He was generous."
    assert_selector "article.collection-story blockquote.collection-story__excerpt p", text: "Wes Walters (b. 1928) Tree, 1996"
    assert_selector "article.collection-story h3 a", exact_text: "Joseph Brown" # the excerpt is not part of the link's name
  end

  test "no excerpt on another record's page" do
    render_inline NexusCcs::CollectionStoriesComponent.new(stories: [ mapped_story ], document: SolrDocument.new("id" => "emu_mc-1"))

    assert_no_selector ".collection-story__excerpt"
  end
end
