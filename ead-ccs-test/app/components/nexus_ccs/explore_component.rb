# frozen_string_literal: true

module NexusCcs
  # The home page's "Explore the collections" section: a heading, one line and its See all link, then a tile for each collection as the
  # University's Museums and Collections index lists them (HomeCollections, SimpleListingComponent), each opening its records in the
  # search. Renders nothing when Solr cannot say which collections have records here and nothing is kept (ExploreEntryPoints).
  class ExploreComponent < ViewComponent::Base
    def initialize(overview: ExploreEntryPoints.overview)
      @overview = overview
    end

    attr_reader :overview

    def render? = overview.any?
  end
end
