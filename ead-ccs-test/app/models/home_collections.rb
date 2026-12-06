# frozen_string_literal: true

# The home page's collections as the University's Museums and Collections index lists them (config/home_collections.yml): its collections,
# the University of Melbourne Art Collection among them as one tile (Dean, 3 Dec 2026), with the same titles and pictures.
# url: the collection's own page on the University's sites, offered where none of its records are here yet.
module HomeCollections
  FILE = Rails.root.join("config/home_collections.yml")
  Item = Data.define(:title, :collection, :image, :url) do
    # The collection's name in the records (collection_ssim): its title unless the file says otherwise
    def value = collection.presence || title
  end

  module_function

  def museums
    @museums ||= Array(YAML.safe_load_file(FILE)["museums"]).map do |row|
      Item.new(title: row["title"].to_s.strip, collection: row["collection"], image: row["image"], url: row["url"].presence)
    end
  end

  # Every collection opens its records in the search, filtered to it (Dean, 3 Dec 2026: the results page, not its Browse page), and
  # never another site (Dean, 7 Dec 2026). A collection none of whose records are here yet opens the same search: its empty results
  # page says so and offers the collection's University page (not_here_yet, catalog/_zero_results).
  def path(item, helpers) = helpers.search_action_path(BrowseHubs.query(ExploreEntryPoints::COLLECTION_FIELD, item.value))

  # The collection whose whole-collection search this is (the search a tile opens: that one filter, nothing typed), or nil. Asked by the
  # empty results page only, so an answer means none of the collection's records are here yet.
  # params: the search state's parameters (string keys)
  def not_here_yet(params)
    filters = params["f"].to_h
    return if params["q"].present? || params["f_inclusive"].present? || params["range"].present? || params["clause"].present?
    return unless filters.keys == [ ExploreEntryPoints::COLLECTION_FIELD ] && Array(filters.values.first).one?

    museums.find { |item| item.value == Array(filters.values.first).first }
  end

  # An image on another site (the University's), not one of this site's own (app/assets/images)
  def external?(path) = path.to_s.start_with?("http://", "https://")
end
