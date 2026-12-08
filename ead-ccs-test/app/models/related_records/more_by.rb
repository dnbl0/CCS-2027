# frozen_string_literal: true

module RelatedRecords
  # The record page's way on from Related records (plan step 5, decision 27): "More by Bernard Hall", the catalogue filtered to the
  # record's maker, as the header's browse menus open a value (BrowseMenu.query: every record, with or without a picture). Only for
  # the first specific maker (Reason.specific?: "Unknown" is no maker) who has more records than this one, so the link never opens
  # just the record the visitor is on. Nil otherwise, and when Solr can't say.
  class MoreBy
    FIELD = "creator_ssim"
    CACHE_TTL = 1.hour

    # count: how many records the index holds by a maker; the page's is Solr's (records_by), a test's a lambda
    def self.for(record, count: method(:records_by))
      maker = Array(record[FIELD]).find { |value| Reason.specific?(value) }
      new(maker) if maker && count.call(maker).to_i > 1
    end

    # How many records the index holds by a maker, kept for an hour; 0 when Solr is unavailable
    def self.records_by(maker)
      Rails.cache.fetch(SuppressedRecord.cache_key("related_records/more_by/#{Digest::SHA256.hexdigest(maker)}"), expires_in: CACHE_TTL) do
        SolrGuard.run do
          Blacklight.default_index.connection.get("select", params: { q: "*:*", fq: "{!term f=#{FIELD}}#{maker}", rows: 0, wt: "json" })
        end.dig("response", "numFound").to_i
      end
    rescue *SolrGuard::FAILURES, SolrGuard::Unavailable
      0
    end

    def initialize(maker)
      @maker = maker
    end

    def name = Reason.person(@maker)

    def search_params = BrowseMenu.query(FIELD, @maker)
  end
end
