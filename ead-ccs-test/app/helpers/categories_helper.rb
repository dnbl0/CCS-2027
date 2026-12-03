# frozen_string_literal: true

# The Browse page's sections (the collections and named collections, CCS-19) on the home page's layouts (docs/card-layouts.md), one
# of them on a band of colour. (Object types, classifications, materials, places, time, makers and subjects were removed on 3 Dec 2026.)
module CategoriesHelper
  # slug => [layout, how many cards, band colour or nil]. stack: Google's fanned stack; bare: its picture-only stack; cluster: its block
  # of different sizes; carousel: its story carousel (the eras, a sequence in time)
  CATEGORY_LAYOUTS = {
    "collections" => [ :cluster, 4, "var(--ccs-explore-tint-2)" ],
    "named-collections" => [ :stack, 5, nil ]
  }.freeze

  # The Browse page's sections, in order (docs/ia-audit-handover.md): each category's values in its layout
  BROWSE_SECTIONS = [ { dimension: "collections" }, { dimension: "named-collections" } ].freeze

  def category_layout(dimension) = CATEGORY_LAYOUTS.fetch(dimension.slug, [ :stack, 5, nil ])

  # A section's cards: the values with the most records whose picture no earlier section used (the page shows no picture twice), a value
  # with no picture of its own borrowing one of its records' from anywhere
  def category_section_tiles(dimension, tiles, count)
    @category_pictures_used ||= Set.new
    candidates = tiles.first(count * 3)
    borrowed = borrowed_pictures(dimension, candidates)
    chosen = []
    candidates.each do |category|
      break if chosen.size == count

      tile = category_tile(category, dimension)
      picture = borrowed&.value(dimension.field, category.value)
      tile = tile.with(image: DamImage.sized(AssetVersion.url(picture.src), 600), width: nil, height: nil) if tile.image.nil? && picture
      next unless tile.image && @category_pictures_used.add?(category_picture_key(tile.image)) # a picture already on the page: passed over
      chosen << tile
    end
    chosen
  end

  private

  # A picture from anywhere in the collections for each value that has none of its own (most object types): one grouped request for the
  # section's values, kept for a day (Browse::FacetPictures#prepare); nil when every value has its own
  def borrowed_pictures(dimension, categories)
    missing = categories.reject { |category| NexusCcs::ExploreCardComponent.image?(category, remote: true) }
    Browse::FacetPictures.new([]).prepare(missing.map { |category| [ dimension.field, [ category.value ] ] }) if missing.any?
  end

  # The same picture at any size: its file name
  def category_picture_key(src)
    File.basename(URI.parse(src.to_s).path.to_s)
  rescue URI::InvalidURIError
    src.to_s
  end
end
