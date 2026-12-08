# frozen_string_literal: true

module NexusCcs
  # A story or theme as a card on the Stories page and in "You may also like" (after the National Gallery of Art's Stories cards): its
  # picture, its kind, its title (the link), a line of summary and, for a story, its date. feature: the large one, the picture beside
  # the words on a wide window. With no picture it is a text card, with no empty frame. A story's own picture may come from a site
  # that refuses it: story_image_controller.js then shows its record's (tile.fallback), or makes it a text card.
  #
  # for_story and for_theme are the one place that decides what a card says: a story's kind is the short name of the site that first
  # published it ("Collections magazine"), or "Story" for one of this site's, and a story first published elsewhere is dated by its
  # month. The record page's stories are another card on purpose (CollectionStoryComponent: the search results' card, no picture).
  class StoryCardComponent < ViewComponent::Base
    # tile: HomeSections::Tile (its title, text, path, image and fallback picture)
    def self.for_story(story, tile:, feature: false)
      kind = story.category.present? ? Stories.short_site(story.category) : I18n.t("nexus_ccs.stories.kind_story")
      new(tile: tile, kind: kind, date: story.date, month_only: story.source.present?, feature: feature)
    end

    def self.for_theme(tile) = new(tile: tile, kind: I18n.t("nexus_ccs.stories.kind_theme"))

    def initialize(tile:, kind:, date: nil, month_only: false, feature: false, heading: :h3)
      @tile, @kind, @date, @month_only, @feature, @heading = tile, kind, date, month_only, feature, heading
    end

    attr_reader :tile, :kind, :feature, :heading

    def date_text = (l(@date, format: @month_only ? "%B %Y" : "%-d %B %Y") if @date)

    def card_classes = [ "story-card", ("story-card--feature" if feature), ("story-card--text" unless tile.image) ]

    def image_data
      return unless tile.image

      { controller: "story-image", story_image_fallback_value: tile.fallback, story_image_text_class_value: "story-card--text" }.compact
    end
  end
end
