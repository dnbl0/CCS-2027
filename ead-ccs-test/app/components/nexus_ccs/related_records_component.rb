# frozen_string_literal: true

module NexusCcs
  # The record page's Related records (Dean, 4 Dec 2026): a section of its own under the record, headed, with up to four records drawn
  # as the search results' card (ResultCardComponent), so a record looks the same here as in the results. The records are Blacklight's
  # More Like This from the record page's request (SolrDocument#more_like_this: Solr's MLT, removed records left out). No section at all
  # when Solr found none.
  class RelatedRecordsComponent < ViewComponent::Base
    HEADING_ID = "related-records-heading"
    # The cards' titles sit one level under the section's h2
    CARD_TITLE_TAG = :h3

    def initialize(document:)
      @document = document
    end

    def related = @related ||= @document.more_like_this

    def render? = related.any?

    # A card as the results' list view draws it (its presenter and partials)
    def card(related_document)
      ResultCardComponent.new(title_tag: CARD_TITLE_TAG, document: helpers.document_presenter(related_document),
                              partials: helpers.blacklight_config.view_config(:list).partials)
    end
  end
end
