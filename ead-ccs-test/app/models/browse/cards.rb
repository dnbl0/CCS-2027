# frozen_string_literal: true

module Browse
  # The picture wall of a Browse page (collections, named collections; BrowseHubs): its "All" view. A card is a value, a picture of one of
  # its records and the search that opens every record with it (BrowseHubs.query: the hub's own facet filter), opening its own page.
  #
  # The values are found with the index's own facets (as Blacklight's facet fields are): the facet counts only the records that have a
  # thumbnail and are not sensitive, so every value offered has something to show, and the values with the most such records come first.
  # A value whose pictures a result card would not show (AccessPolicy.view?) is passed over for the next, so every card has a picture
  # while the index has enough values that do; no picture is shown twice. The description is worked out from the value's own records (the
  # kinds of record and the collections that hold most of them), so nothing is written by hand and nothing is invented. Wording is a
  # placeholder: the collections team has not approved it. The cards are kept for a day, and the last good copy for a month, as BrowseHubs.
  module Cards
    CACHE_KEY = "browse_cards/v5" # v5: collections and named collections only (3 Dec 2026)
    LAST_GOOD_KEY = "browse_cards/last_good/v5"
    # The values looked at, most records with a thumbnail first
    CANDIDATES = 40
    PER_VALUE = 20 # records looked at for one value's picture
    THUMBNAIL_FILTERS = [ "thumbnail_path_ssi:*", "-restrictions_tsi:sensitive", ViewingClassification::EXCLUDE_RESTRICTED ].freeze
    # path: the value's own page (a collection's or named collection's)
    Card = Data.define(:label, :count, :query, :image, :intro, :path)

    def self.path(hub, entry) = BrowseHubs.value_path(hub, entry["label"])

    def self.field(hub) = hub.field

    def self.query(hub, entry) = BrowseHubs.query(field(hub), entry["label"])

    # [{ "label", "count", "image" }, ...]; nil when Solr cannot answer. count: how many cards
    def self.build(hub, count:)
      candidates = candidates(hub, limit: [ CANDIDATES, count * 2 ].max)
      return if candidates.nil?

      used = []
      cards = candidates.each_with_object([]) do |candidate, chosen|
        break chosen if chosen.size >= count

        image = example_image(hub, candidate, used)
        next unless image

        used << image[:id]
        chosen << candidate.merge("image" => image)
      end
      cards
    rescue *SolrGuard::FAILURES, RSolr::Error::Http, SolrGuard::Unavailable => e
      Rails.logger.warn("Browse cards unavailable: #{e.class}")
      nil
    end

    # The values that have records with a thumbnail, most first, from one facet request
    def self.candidates(hub, limit: CANDIDATES)
      response = Discovery.search(q: "*:*", rows: 0, facet: true, fq: THUMBNAIL_FILTERS, "facet.field": field(hub), "facet.limit": limit * 2, "facet.mincount": 1, "facet.sort": "count")
      pairs = response.dig("facet_counts", "facet_fields", field(hub)).to_a.each_slice(2).to_a
      pairs.reject { |value, _count| Browse.noise?(value) }.first(limit).map { |value, count| { "label" => value, "count" => count.to_i } }
    end

    def self.group_filter(hub, candidate) = "#{field(hub)}:#{SolrQuery.phrase(candidate["label"])}"

    # The first record, in id order, that a result card would show a picture for: its asset may be seen (AccessPolicy.view?, so not a
    # withheld one) and it is not sensitive (Sensitivity). The picture is as the Explore tiles keep it; its size is known only for a thumbnail
    # this server holds (the DAM's are on its own host).
    def self.example_image(hub, candidate, used)
      response = Discovery.search(q: "*:*", sort: "id asc", rows: PER_VALUE, fq: THUMBNAIL_FILTERS + [ group_filter(hub, candidate) ],
                                  fl: (Discovery::FIELDS + [ field(hub) ]).uniq.join(","))
      shown = response.documents.select do |document|
        !used.include?(document.id.to_s) && AccessPolicy.view?(document) && !Sensitivity.sensitive?(document) && document["thumbnail_path_ssi"].present?
      end
      document = shown.first
      return unless document

      path = document["thumbnail_path_ssi"].to_s
      width, height = ImageDimensions.for_path(path)
      { id: document.id.to_s, title: Array(document["title_tsim"]).first.to_s.strip.presence || "Untitled record", path: path, width: width, height: height }
    end

    # A Browse page's picture wall (after Google Arts & Culture's Places): the WALL values with the most pictured records, each with one
    # picture, kept for a day as the cards are
    WALL = 48

    def self.wall(hub, count: WALL, kind: "wall/v2")
      kept = cached(hub, kind) { with_totals(hub, build(hub, count: count)) }
      return [] if kept.blank?

      kept.map do |entry|
        Card.new(label: entry["label"].to_s.upcase_first, count: entry["total"] || entry["count"], query: query(hub, entry), image: ExploreEntryPoints.build_image(entry["image"]), intro: nil,
                 path: path(hub, entry))
      end
    end

    # Each wall card's number of records: every record with the value, not only those with a picture (the cards are found among the
    # pictured ones), from one facet request, so the wall says what the list and the search say
    def self.with_totals(hub, cards)
      return cards if cards.blank?

      pairs = Discovery.search(q: "*:*", rows: 0, facet: true, "facet.field": field(hub), "facet.limit": -1, "facet.mincount": 1)
                       .dig("facet_counts", "facet_fields", field(hub)).to_a.each_slice(2).to_h
      totals = cards.to_h { |card| [ card["label"], pairs[card["label"]] ] }
      cards.map { |card| totals[card["label"]] ? card.merge("total" => totals[card["label"]].to_i) : card }
    rescue *SolrGuard::FAILURES, RSolr::Error::Http, SolrGuard::Unavailable
      cards
    end

    def self.cached(hub, kind = nil)
      key = SuppressedRecord.cache_key([ CACHE_KEY, hub.slug, kind ].compact.join("/"))
      last_good = SuppressedRecord.cache_key([ LAST_GOOD_KEY, hub.slug, kind ].compact.join("/"))
      # race_condition_ttl: when the day is up one request builds the cards while the others are still given the old ones
      Rails.cache.fetch(key, expires_in: 1.day, race_condition_ttl: 30.seconds, skip_nil: true) do
        fetched = yield
        Rails.cache.write(last_good, fetched, expires_in: 30.days) if fetched
        fetched
      end || Rails.cache.read(last_good)
    end

    # Builds the wall of every hub now (rake browse:warm_cards), so no visitor waits for the first build of the day
    def self.warm = BrowseHubs.all.each { |hub| wall(hub) }

    private_class_method :build, :field, :candidates, :group_filter, :example_image, :cached
  end
end
