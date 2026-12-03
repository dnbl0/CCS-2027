# frozen_string_literal: true

module NexusCcs
  # The record page's Related records (Dean, 4 Dec 2026): Blacklight's More Like This card, as Blacklight's show sidebar draws it,
  # with two changes to its template. Its title is an h2, so the section is in the page's outline and a screen reader's list of
  # headings, and it says "Related records" (Blacklight's says "More Like This" and is not translatable). Up to four records
  # (SolrDocument#more_like_this); no section at all when Solr found none.
  class RelatedRecordsComponent < Blacklight::Document::MoreLikeThisComponent
  end
end
