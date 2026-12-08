# frozen_string_literal: true

require "test_helper"

# A story or theme as a card on the Stories page and in "You may also like" (after the National Gallery of Art's Stories cards):
# its picture, its kind, its title (the link), a line of summary and, for a story, its date. One place decides what a story's card
# says: the kind is the short name of the site that first published it ("Collections magazine"), or "Story" for one of this site's;
# a story first published elsewhere is dated by its month.
class StoryCardComponentTest < ViewComponent::TestCase
  def tile(image: nil, title: "Despair, 1952") = HomeSections::Tile.new(title: title, text: "Bernard Hall's last great painting.",
                                                                          path: "/browse/stories/despair", image: image, lead: false,
                                                                          cta: nil, external: false, width: nil, height: nil, fallback: nil)

  def story(site: nil, date: Date.new(2010, 6, 1), source: nil)
    Stories::Story.new(slug: "despair", title: "Despair, 1952", summary: "", hero: nil, author: nil, date: date, body: "",
                       category: site, image: nil, source: source, records: [], html: true, draft: false)
  end

  def magazine = Stories::Source.new(name: "Collections", url: "https://unimelb.edu.au/a.pdf", licence: nil, licence_url: nil, full_text: nil)

  test "a story from another site: its kind is the site's short name, dated by its month" do
    render_inline NexusCcs::StoryCardComponent.for_story(story(site: "University of Melbourne Collections magazine", source: magazine), tile: tile)

    assert_selector "article.story-card .story-card__kind", exact_text: "Collections magazine"
    assert_selector ".story-card__date", exact_text: "June 2010"
    assert_selector "h3.story-card__title a.story-card__link[href='/browse/stories/despair']", exact_text: "Despair, 1952"
    assert_selector ".story-card__summary", exact_text: "Bernard Hall's last great painting."
  end

  test "one of this site's stories: its kind is Story, dated by its day" do
    render_inline NexusCcs::StoryCardComponent.for_story(story(date: Date.new(2026, 12, 8)), tile: tile)

    assert_selector ".story-card__kind", exact_text: "Story"
    assert_selector ".story-card__date", exact_text: "8 December 2026"
  end

  test "a theme: its kind is Theme, with no date" do
    render_inline NexusCcs::StoryCardComponent.for_theme(tile)

    assert_selector ".story-card__kind", exact_text: "Theme"
    assert_no_selector ".story-card__date"
  end

  test "with no picture, a text card with no empty frame; with one, a picture the title's link already names" do
    render_inline NexusCcs::StoryCardComponent.for_story(story, tile: tile)
    assert_selector "article.story-card.story-card--text"
    assert_no_selector ".story-card__media"

    render_inline NexusCcs::StoryCardComponent.for_story(story, tile: tile(image: "/media/despair.jpg"))
    assert_no_selector ".story-card--text"
    assert_selector "a.story-card__media[tabindex='-1'][aria-hidden='true'] img[alt=''][loading=lazy][src='/media/despair.jpg']"
  end

  test "the feature: the large card, its picture loaded first" do
    render_inline NexusCcs::StoryCardComponent.for_story(story, tile: tile(image: "/media/despair.jpg"), feature: true)

    assert_selector "article.story-card.story-card--feature img[loading=eager]"
  end
end
