# frozen_string_literal: true

# The Browse pages (/browse/collections, /browse/named-collections): every collection and named collection (CCS-19), each opening all
# its records (the any_assets marker keeps the default "With a digital asset" filter off, docs/adr/0004). The other ways in (object
# types, classifications, materials, places, time, makers, subjects, colours) were removed on 3 Dec 2026: no approved Jira ticket covers
# them (docs/removed-features-2027.md).
#
# A list is one Solr request for all the values and their counts, kept for a day, and the last good list for a month, as
# BrowseMenu does (CCS-147). If Solr cannot answer and nothing is kept, there is no list (nil) and the page says so.
module BrowseHubs
  Hub = Data.define(:slug, :title, :singular, :field, :intro) do
    def path(**params) = SitePrefix.routes.category_path(slug, params.compact_blank)
  end
  OTHER_LETTER = "#"
  MOST_RECORDS = 100 # the list shown before a letter is chosen

  HUBS = [
    Hub.new("collections", "Collections", "collection", "collection_ssim", "The University's collections whose records are in Collections Navigator."),
    Hub.new("named-collections", "Named collections", "named collection", "named_collection_ssim", "Groups of records within a collection, often a gift or a bequest.")
  ].freeze

  def self.all = HUBS

  # The order the Browse page's sections and the header's Browse menu follow (CategoriesHelper::BROWSE_SECTIONS)
  def self.in_menu_order = HUBS

  def self.find(slug) = HUBS.find { |hub| hub.slug == slug.to_s }

  # A value's own page (its collection or named collection page), or nil (it opens the search)
  def self.value_path(hub, value)
    return if Browse.noise?(value)

    SitePrefix.routes.collection_landing_path(kind: hub.slug, slug: Browse::Slug.build(hub.slug, value.to_s))
  end

  # The search that opens every record with this value
  def self.query(field, value) = { any_assets: "1", f: { field => [ value ] }, search_field: "all_fields" }

  # [[value, count], ...], most records first; nil when Solr cannot answer and nothing is kept
  def self.values(hub, connection = nil)
    cached(hub.slug) do
      pairs = facet_pairs(hub, connection)
      pairs&.sort_by { |value, count| [ -count, value.to_s ] }
    end
  end

  # The letters the values start with, in order; # (last) for names that start with a digit or a sign
  def self.letters(values) = values.map { |value, _count| letter_of(value) }.uniq.sort_by { |letter| letter == OTHER_LETTER ? "~" : letter }

  # The values under one letter, alphabetically
  def self.for_letter(values, letter)
    values.select { |value, _count| letter_of(value) == letter }.sort_by { |value, _count| I18n.transliterate(value.to_s).downcase }
  end

  def self.letter_of(value)
    first = I18n.transliterate(value.to_s).strip[0].to_s.upcase
    first.match?(/\A[A-Z]\z/) ? first : OTHER_LETTER
  end

  def self.cached(slug)
    Rails.cache.fetch(SuppressedRecord.cache_key("browse_hubs/v1/#{slug}"), expires_in: 1.day, skip_nil: true) do
      fetched = yield
      Rails.cache.write(SuppressedRecord.cache_key("browse_hubs/last_good/v1/#{slug}"), fetched, expires_in: 30.days) if fetched
      fetched
    end || Rails.cache.read(SuppressedRecord.cache_key("browse_hubs/last_good/v1/#{slug}"))
  end

  def self.facet_pairs(hub, connection)
    response = SolrGuard.run do
      (connection || Blacklight.default_index.connection).get("select", params: {
        q: "*:*", rows: 0, wt: "json", facet: true, "facet.field": hub.field, "facet.limit": -1, "facet.mincount": 1, "facet.sort": "count"
      })
    end
    response.dig("facet_counts", "facet_fields", hub.field).to_a.each_slice(2).to_a
  rescue *SolrGuard::FAILURES, RSolr::Error::Http, SolrGuard::Unavailable => e
    Rails.logger.warn("Browse list unavailable: #{e.class}")
    nil
  end

  private_class_method :cached, :facet_pairs, :letter_of
end
