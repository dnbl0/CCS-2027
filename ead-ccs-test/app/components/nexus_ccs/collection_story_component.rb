# frozen_string_literal: true

module NexusCcs
  # One story in "Stories from our collection" (CollectionStoriesComponent): the search results' card without media
  # (ResultCardComponent's markup and result_card.css), so it looks like every other card on the site: the headline (an h3 linking to
  # the story's page on this site), the summary, then "Article" and the site that first published it as its lines. No picture.
  class CollectionStoryComponent < ViewComponent::Base
    def initialize(story:)
      @story = story
    end

    attr_reader :story
  end
end
