# frozen_string_literal: true

module NexusCcs
  # The record page's Related records (Dean, 4 Dec 2026): a section of its own under the record, headed, with up to four records drawn
  # as the search results' card (ResultCardComponent), so a record looks the same here as in the results. The records are Blacklight's
  # More Like This from the record page's request (SolrDocument#more_like_this: Solr's MLT, removed records and records without a
  # picture left out). The list's class says how many cards it holds (one to four), so its layout follows. No section at all when
  # none are left. It ends with "More by [maker]" (RelatedRecords::MoreBy) when the record's maker has other records.
  class RelatedRecordsComponent < ViewComponent::Base
    HEADING_ID = "related-records-heading"
    # The cards' titles sit one level under the section's h2
    CARD_TITLE_TAG = :h3

    # maker_records: how many records the index holds by a maker (Solr's count; a test's lambda)
    def initialize(document:, maker_records: RelatedRecords::MoreBy.method(:records_by))
      @document = document
      @maker_records = maker_records
    end

    def related = @related ||= @document.more_like_this

    def render? = related.any?

    def more_by = defined?(@more_by) ? @more_by : (@more_by = RelatedRecords::MoreBy.for(@document, count: @maker_records))

    # record-related__list--1 … --4: the layout for that many cards (record_classic.css)
    def list_class = "record-related__list record-related__list--#{related.size}"

    # A card as the results' list view draws it (its presenter and partials)
    def card(related_document)
      ResultCardComponent.new(title_tag: CARD_TITLE_TAG, document: helpers.document_presenter(related_document),
                              partials: helpers.blacklight_config.view_config(:list).partials,
                              reason: RelatedRecords::Reason.for(@document, related_document)&.to_s)
    end
  end
end
