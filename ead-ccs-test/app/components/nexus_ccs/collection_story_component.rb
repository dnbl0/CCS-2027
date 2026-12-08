# frozen_string_literal: true

module NexusCcs
  # One story in "Stories from our collection" (CollectionStoriesComponent): the search results' card without media
  # (ResultCardComponent's markup and result_card.css), so it looks like every other card on the site: the headline (an h3 linking to
  # the story's page on this site), what the story is about (its standfirst), the words of it that name this record, quoted (why
  # it is here), then "Article" and the site that first published it as its lines. No picture.
  class CollectionStoryComponent < ViewComponent::Base
    # record_id: the record whose page this is, for the words of the story that name it (CollectionStories::Story#excerpt_for)
    def initialize(story:, record_id: nil)
      @story = story
      @record_id = record_id
    end

    attr_reader :story

    def excerpt = (story.excerpt_for(@record_id) if @record_id)
  end
end
