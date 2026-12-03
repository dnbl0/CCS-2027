# frozen_string_literal: true

# The home page's "Explore the collections" section: the real collections (collection_ssim), most records first, with the exact count,
# as chosen in config/explore_kinds.yml. (Its record types, places and periods were removed with the home page's other sections and the
# Browse pages for them, 3 Dec 2026: no approved Jira ticket.)
#
# Every link opens all the matching records through an existing /catalog facet URL; the any_assets marker keeps the default "With a
# digital asset" filter off (docs/adr/0004). No new routes.
#
# The numbers come from one Solr request, kept for a day, and the last good answer for a month, as BrowseMenu does (CCS-147). If Solr
# cannot answer and nothing is kept, there is no overview and the home page leaves the section out.
#
# Each collection tile may carry one example image (the University's Listings component "with images"): a record of the collection whose
# asset anyone may download (AccessPolicy :open), that is not sensitive (Sensitivity), whose thumbnail this server holds so its size is
# known (ImageDimensions). It is chosen in the same refresh as the numbers (one more Solr request per collection) and kept with them.
# A tile with no such record has no image, and the section draws its designed text-only face; that is the usual case (about 137 of
# 49,000 records have an image). The Indigenous Collections tile never has one (cultural review pending, docs/explore.md). Nothing
# else about a record, and no path of a withheld record, is ever kept here.
module ExploreEntryPoints
  Image = Data.define(:id, :title, :path, :width, :height)
  # A collection tile: its name, the exact number of records, the search that opens them, an optional example image, and its tint (1..TINTS)
  Tile = Data.define(:label, :count, :query, :image, :tint, :intro) do
    def initialize(label:, count:, query:, image:, tint:, intro: nil) = super
  end
  Overview = Data.define(:collections) do
    def any? = collections.present?
  end
  COLLECTION_FIELD = "collection_ssim"
  CLASSIFICATION_FIELD = "classification_ssim"
  OBJECT_TYPE_FIELD = "object_type_ssim"
  PLACE_FIELD = "production_place_ssim"
  DATE_FIELD = "date_start_isi"
  CONFIG_PATH = Rails.root.join("config/explore_kinds.yml")
  CACHE_KEY = "explore_entry_points/v8"
  LAST_GOOD_KEY = "explore_entry_points/last_good/v7"
  # The tints of the collection tiles (--ccs-explore-tint-1 to -6 in tokens/semantic.css)
  TINTS = 6
  # Records looked at, in id order, for each collection's example image
  IMAGE_CANDIDATES = 40
  THUMBNAIL_DIRECTORY = "/digital-assets/thumbs/"
  # BC dates are real (negative years), so the first period has no lower bound worth showing
  EARLIEST_YEAR = -10_000
  FACET_LIMIT = 2000

  def self.config = (@config ||= YAML.safe_load_file(CONFIG_PATH).freeze)

  # counts: as ExploreEntryPoints.counts returns them (empty when Solr is unavailable)
  def self.overview(counts = self.counts)
    return Overview.new([]) if counts.blank?

    Overview.new(collection_tiles(counts))
  end

  def self.counts(connection = nil)
    Rails.cache.fetch(SuppressedRecord.cache_key(CACHE_KEY), expires_in: 1.day, skip_nil: true) do
      fetched = fetch_counts(connection || Blacklight.default_index.connection)
      Rails.cache.write(SuppressedRecord.cache_key(LAST_GOOD_KEY), fetched, expires_in: 30.days) if fetched
      fetched
    end || Rails.cache.read(SuppressedRecord.cache_key(LAST_GOOD_KEY)) || {}
  end

  def self.fetch_counts(connection)
    response = SolrGuard.run do
      connection.get("select", params: {
        q: "*:*", rows: 0, wt: "json", facet: true, "facet.mincount": 1, "facet.limit": FACET_LIMIT, "facet.sort": "count",
        "facet.field": COLLECTION_FIELD
      })
    end
    fetched = parse(response)
    fetched.merge("images" => fetch_images(fetched["collections"]))
  rescue RSolr::Error::Http, RSolr::Error::ConnectionRefused, RSolr::Error::Timeout, Faraday::Error, SystemCallError, Timeout::Error => e
    Discovery.log_failure("Explore entry points", e)
    nil
  end

  # The facet part of a Solr response, as the plain data that is kept: the collections as [value, count] pairs. Needs no Solr, so it is
  # tested on its own.
  def self.parse(response)
    facets = response.dig("facet_counts", "facet_fields") || {}
    { "collections" => collection_pairs(facets[COLLECTION_FIELD]) }
  end

  def self.collection_pairs(list)
    rules = config["collections"]
    list.to_a.each_slice(2).to_a
        .reject { |value, count| rules["hide"].include?(value) || count.to_i < rules["minimum_records"] }
        .first(rules["limit"])
  end

  # { collection name => { id:, title:, path:, width:, height: } } for the collections that have an example record. A failure here costs
  # the images, not the numbers.
  def self.fetch_images(collection_pairs)
    collection_pairs.to_a.filter_map do |name, _count|
      next if text_only?(name)

      image = example_image("#{COLLECTION_FIELD}:#{SolrQuery.phrase(name)}")
      [ name, image ] if image
    end.to_h
  rescue StandardError => e
    Discovery.log_failure("Explore example images", e)
    {}
  end

  def self.text_only?(name) = config.dig("collections", "text_only").include?(name)

  # The first record, in id order, that Discovery.pickable? allows (AccessPolicy :open, not Sensitivity.sensitive?) and whose thumbnail
  # is a file this server holds. The Solr filters narrow the search; the Ruby checks decide.
  def self.example_image(group_filter)
    fq = [ FreeReuse.filter_query, "has_digital_asset_bsi:true", "-restrictions_tsi:sensitive", "{!prefix f=thumbnail_path_ssi}#{THUMBNAIL_DIRECTORY}", group_filter ]
    response = Discovery.search(q: "*:*", sort: "id asc", rows: IMAGE_CANDIDATES, fq: fq)
    response.documents.each do |document|
      next unless Discovery.pickable?(document)

      path = document["thumbnail_path_ssi"].to_s
      width, height = ImageDimensions.for_path(path)
      title = Array(document["title_tsim"]).first.to_s.strip.presence || "Untitled record"
      return { id: document.id.to_s, title: title, path: path, width: width, height: height } if width && path.start_with?(THUMBNAIL_DIRECTORY)
    end
    nil
  end

  def self.period_query(first, last) = "#{DATE_FIELD}:[#{first} TO #{last}]"

  # Used only when FILM_ALL_COLLECTIONS is set (made for the 2027 showcase film): every University collection as a tile, with the collection
  # thumbnails supplied for the film. No record counts are shown, as most of these collections have no records in this index yet.
  FILM_COLLECTIONS = [
    [ "University Art Collection", "/film-thumbs/00-university-art-collection.jpg", 1200, 600 ],
    [ "Architecture, Building and Planning Library Rare Material Collection", "/film-thumbs/01-architecture-building-and-planning-library-rare-material-collection.jpg", 220, 165 ],
    [ "Archives and Special Collections", "/film-thumbs/02-archives-and-special-collections.jpg", 600, 368 ],
    [ "Burnley Campus Archives", "/film-thumbs/03-burnley-campus-archives.png", 672, 417 ],
    [ "Creswick Campus Historical Collection", "/film-thumbs/04-creswick-campus-historical-collection.jpg", 570, 564 ],
    [ "Dookie Campus Historical Collection", "/film-thumbs/05-dookie-campus-historical-collection.png", 220, 165 ],
    [ "Ed Muirhead Physics Museum", "/film-thumbs/06-ed-muirhead-physics-museum.jpg", 600, 400 ],
    [ "F.A. Singleton Earth Sciences Collection", "/film-thumbs/07-f-a-singleton-earth-sciences-collection.jpg", 600, 389 ],
    [ "Engineering and Information Technology Collection", "/film-thumbs/08-engineering-and-information-technology-collection.jpg", 600, 400 ],
    [ "Godfrey Howitt Entomology Collection", "/film-thumbs/09-godfrey-howitt-entomology-collection.png", 277, 179 ],
    [ "Grainger Museum Collection", "/film-thumbs/10-grainger-museum-collection.jpg", 600, 401 ],
    [ "Harry Brookes Allen Museum of Anatomy and Pathology", "/film-thumbs/11-harry-brookes-allen-museum-of-anatomy-and-pathology.jpg", 600, 300 ],
    [ "Henry Forman Atkinson Dental Museum", "/film-thumbs/12-henry-forman-atkinson-dental-museum.jpg", 600, 300 ],
    [ "International House Collection", "/film-thumbs/13-international-house-collection.jpg", 600, 403 ],
    [ "Law Rare Books Collection", "/film-thumbs/14-law-rare-books-collection.jpg", 400, 300 ],
    [ "Medical History Museum", "/film-thumbs/15-medical-history-museum.jpg", 600, 300 ],
    [ "MONIAC Economics Model Machine", "/film-thumbs/16-moniac-economics-model-machine.png", 343, 216 ],
    [ "Musical Instruments Collection: Rare and Historic Examples", "/film-thumbs/17-musical-instruments-collection-rare-and-historic-examples.jpg", 220, 165 ],
    [ "School of Chemistry Collection", "/film-thumbs/18-school-of-chemistry-collection.jpg", 500, 312 ],
    [ "Southbank Library Special Collections", "/film-thumbs/19-southbank-library-special-collections.png", 457, 354 ],
    [ "Tiegs Zoology Museum", "/film-thumbs/20-tiegs-zoology-museum.jpg", 400, 300 ],
    [ "University of Melbourne Herbarium", "/film-thumbs/21-university-of-melbourne-herbarium.jpg", 600, 215 ],
    [ "Veterinary Science Anatomy Collection", "/film-thumbs/22-veterinary-science-anatomy-collection.png", 220, 165 ],
    [ "Victorian College of the Arts Film and Television Archives", "/film-thumbs/23-victorian-college-of-the-arts-film-and-television-archives.png", 260, 173 ],
    [ "Visual Cultures Resource Centre", "/film-thumbs/24-visual-cultures-resource-centre.jpg", 1200, 403 ]
  ].freeze

  def self.film_tiles
    FILM_COLLECTIONS.each_with_index.map do |(name, path, width, height), index|
      Tile.new(label: name, count: nil, query: BrowseHubs.query(COLLECTION_FIELD, name),
               image: Image.new(id: "film-#{index}", title: name, path: path, width: width, height: height), tint: (index % TINTS) + 1)
    end
  end

  def self.collection_tiles(counts)
    return film_tiles if ENV["FILM_ALL_COLLECTIONS"].present?

    images = counts["images"] || {}
    counts["collections"].to_a.each_with_index.map do |(name, count), index|
      image = build_image(images[name]) unless text_only?(name)
      Tile.new(label: name, count: count.to_i, query: BrowseHubs.query(COLLECTION_FIELD, name), image: image, tint: (index % TINTS) + 1)
    end
  end

  def self.build_image(image)
    return unless image.is_a?(Hash)

    Image.new(**image.symbolize_keys.slice(*Image.members))
  rescue ArgumentError
    nil
  end

  private_class_method :fetch_counts, :fetch_images, :example_image, :collection_pairs, :collection_tiles
end
