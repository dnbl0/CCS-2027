# frozen_string_literal: true

module NexusCcs
  # "Stories from our collection" on a record page (CollectionStories; Dean, 7 Dec 2026): articles about this object, in a section of
  # its own on a light grey band, apart from Related records. Up to four stories, as text cards (CollectionStoryComponent: no
  # pictures), each linking to the story's page on this site, where it can be read in full. The list's class says how many cards it
  # holds (one to four), so its layout follows (collection_stories.css). Drawn only when the record has a story; no count is shown.
  class CollectionStoriesComponent < ViewComponent::Base
    LIMIT = 4

    def initialize(stories:)
      @stories = stories.first(LIMIT)
    end

    attr_reader :stories

    def render? = stories.any?

    # collection-story-grid--1 … --4: the layout for that many cards
    def list_class = "collection-story-grid collection-story-grid--#{stories.size}"
  end
end
