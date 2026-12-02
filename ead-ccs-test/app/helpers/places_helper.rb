# frozen_string_literal: true

# The Browse pages' tiles (browse/hub): each value as a tile of the home page's mosaic (NexusCcs::MosaicComponent), its picture whole with
# its name under it (no number of records: the site shows no counts, docs/handover-home-bento.md), opening its own page (a place, maker, subject or period) or else its records in the search
module PlacesHelper
  def hub_tile(card, list)
    image = NexusCcs::ExploreCardComponent.image?(card, remote: true) ? card.image : nil
    HomeSections::Tile.new(title: card.label, text: nil,
                           path: card.path || search_action_path(card.query), image: image && DamImage.sized(AssetVersion.url(image.path), 600),
                           lead: false, cta: nil, external: false, width: image&.width, height: image&.height)
  end

  # Explore by place's pins (place_explorer_controller.js): every place on the map, with its region and line, and for a place with a card
  # (Explore::PlaceCards) its own page and a small picture for its popup; any other place opens its records in the search
  def place_explorer_markers(places, cards)
    by_key = cards.index_by(&:key)
    places.markers.each_with_index.map do |marker, key|
      card = by_key[key]
      picture = DamImage.sized(AssetVersion.url(card.image.path), 400) if card && NexusCcs::ExploreCardComponent.image?(card, remote: true)
      { key: key, label: marker.label, where: Explore::PlaceCards.where(marker.path), region: Explore::PlaceCards.region(marker.path),
        lat: marker.lat, lon: marker.lon, count: marker.count, href: card&.path || search_action_path(marker.search_query), card: card.present?, image: picture }
    end
  end

  # One value of an entity page's ways in (a kind of record, a period, a place, a maker, a subject) as a mosaic tile: its name and a picture of one of them (Browse::FacetPictures; nil: listed after the mosaic, browse_entities/_facet_tiles)
  def facet_tile(label, path, picture)
    HomeSections::Tile.new(title: label.to_s.upcase_first, text: nil, path: path,
                           image: picture && DamImage.sized(AssetVersion.url(picture.src), 600), lead: false, cta: nil, external: false, width: nil, height: nil)
  end

  # A period of Explore by time (Explore::Timeline::Period): its own page (Browse::Periods, from the year 1000, and "before 1000"), or
  # nil for an earlier one (its records open in the search)
  def timeline_period_path(period)
    return Browse::Periods.before.path if period.before? && period.last == Browse::Periods::FIRST_CENTURY - 1
    return if period.before? || period.first < Browse::Periods::FIRST_CENTURY

    Browse::Periods.for_span(period.first, period.last)&.path
  end

  # A record (On this day, Recently viewed) as the home page's picture tile: its title, its maker and date (RecordCardComponent's line), and
  # its picture where a result card would show one (AccessPolicy, Sensitivity)
  def record_tile(document, lead: false)
    card = NexusCcs::RecordCardComponent.new(document: document)
    HomeSections::Tile.new(title: card.title, text: card.meta.presence, path: solr_document_path(document), image: card.image_path,
                           lead: lead, cta: nil, external: false, width: nil, height: nil)
  end

  # A category's value (Categories::Tile) as a mosaic tile: a collection or named collection opens its own page
  def category_tile(tile, dimension)
    image = NexusCcs::ExploreCardComponent.image?(tile, remote: true) ? tile.image : nil
    image ||= collection_tile_picture(tile.value) if dimension.slug == "collections" # the home page's picture of the collection
    path = (dimension.landing? && landing_path_for(dimension.slug, tile.value)) || search_action_path(tile.query)
    HomeSections::Tile.new(title: tile.value.to_s.upcase_first, text: nil, path: path, image: image && DamImage.sized(AssetVersion.url(image.path), 600),
                           lead: false, cta: nil, external: false, width: image&.width, height: image&.height)
  end

  def collection_tile_picture(name)
    @collection_tile_pictures ||= ExploreEntryPoints.overview.collections.to_h { |tile| [ tile.label, (tile.image if NexusCcs::ExploreCardComponent.image?(tile)) ] }
    @collection_tile_pictures[name]
  end

  # The Themes and Stories pages: each as a mosaic tile with its hero record's picture (when that record may be shown), its words and its
  # own page. items: Themes::Theme or Stories::Story; text: the line under the name
  # fallback: a lambda giving a picture for an item whose hero may not be shown (a theme: its first highlight)
  # A story's picture is its own (from where it was first published) when it has one, else its hero record's, else the first record
  # it is about (Stories); a theme's is its hero record's, else `fallback`. Record pictures pass Showcase.shown? (hero_pictures).
  def discovery_tiles(items, text:, fallback: nil)
    record_ids = items.map { |item| item.hero || Array(item.try(:records)).first }
    heroes, withheld = record_pictures(record_ids.compact)
    items.each_with_index.map do |item, index|
      record_picture = heroes[record_ids[index]] || fallback&.call(item)
      # its own picture unless its record is known to be restricted or sensitive (then no picture at all), as on the record page
      own = (item.try(:image)&.url unless withheld.include?(record_ids[index]))
      sized = record_picture && DamImage.sized(AssetVersion.url(record_picture), 900)
      image = own || sized
      HomeSections::Tile.new(title: item.title, text: text.call(item), path: item.path, image: image,
                             lead: false, cta: nil, external: false, width: nil, height: nil,
                             fallback: (sized if own))
    end
  end

  # { record id => thumbnail path } for the records that may be shown (Showcase.shown?: licensed and not sensitive), in one request
  def hero_pictures(ids) = record_pictures(ids).first

  # [ { record id => thumbnail path } as hero_pictures, the ids of the records found that may not be shown ], in one request.
  # When the index cannot answer, nothing is known: no pictures, and nothing withheld.
  def record_pictures(ids)
    return [ {}, [] ] if ids.empty?

    shown, withheld = Array(Discovery.fetch(ids.uniq)).partition { |document| Showcase.shown?(document) }
    [ shown.select { |document| document["thumbnail_path_ssi"].present? }.to_h { |document| [ document.id.to_s, document["thumbnail_path_ssi"] ] },
      withheld.map { |document| document.id.to_s } ]
  rescue *SolrGuard::FAILURES, SolrGuard::Unavailable
    [ {}, [] ]
  end

  # A theme's first highlight with a picture (the theme page's own Showcase request, so it is cached and shared)
  def theme_picture(theme)
    found = Showcase.call(fq: theme.fq, first: theme.hero, highlights: Showcase::PAGE_HIGHLIGHTS)
    Array(found&.documents).find { |document| document["thumbnail_path_ssi"].present? }&.then { |document| document["thumbnail_path_ssi"] }
  end
end
