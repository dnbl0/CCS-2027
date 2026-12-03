# frozen_string_literal: true

# The home page's collections as the University's Museums and Collections index lists them (config/home_collections.yml): its collections,
# the University of Melbourne Art Collection among them as one tile (Dean, 3 Dec 2026), with the same titles and pictures.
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

  # A collection with records here opens them in the search, filtered to it (Dean, 3 Dec 2026: the results page, not its Browse page).
  # Where this site has none of its records (11 of the collections), the collection's page on the University's sites (url), never a
  # search that finds nothing (docs/ia-audit-handover.md); with no url either, the search all the same.
  # with_records: the names of the collections with records here, when the caller already has them (the header: Categories.kept_values,
  # so it asks Solr nothing); else asked of the collection pages' own list (LandingHelper#landing_path_for)
  def path(item, helpers, with_records: nil)
    search = helpers.search_action_path(BrowseHubs.query(ExploreEntryPoints::COLLECTION_FIELD, item.value))
    return search if with_records ? with_records.include?(item.value) : helpers.landing_path_for("collections", item.value)

    item.url || search
  end

  # A path on another site (the University's): the listing says so to screen readers and opens it as an ordinary link
  def external?(path) = path.to_s.start_with?("http://", "https://")
end
