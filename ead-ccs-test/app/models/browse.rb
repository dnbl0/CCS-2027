# frozen_string_literal: true

# The Browse pages' shared parts (BrowseHubs, BrowseList, BrowseController, the collection pages). The entity pages (one for each maker,
# place, subject, century and decade) were removed on 3 Dec 2026: no approved Jira ticket (docs/removed-features-2027.md).
#
#   Browse::Slug      the address of a value: readable words plus a short hash, so a value is found without a lookup table
#   Browse::Meta      the description, robots and JSON-LD of a Browse page (PageMeta draws it)
#   Browse::Cards     the picture cards of a Browse page's "All" view
#   Browse::SitemapPaths  the Browse pages that are listed in the sitemap
module Browse
  # A collection page with fewer records than this is a thin page: it is reachable and works, but it asks search engines not to
  # index it and is left out of the sitemap (DiscoverySitemap).
  MIN_INDEXED_RECORDS = 5

  # A value that says "nobody is known" is not a value worth a page or a card: "Unknown", "Unknown (posters)", "Anonymous". The records
  # stay searchable.
  NOISE = /\A(unknown|anonymous|unidentified|not specified|n\/a)(\s*\(.*\))?\z/i

  def self.noise?(value) = value.to_s.strip.match?(NOISE) || value.to_s.strip.empty?

  # The query-string search of the records with these facet values (any of them), as the catalog understands it. The
  # any_assets marker keeps the default "With a digital asset" filter off (docs/adr/0004): the page counted every record.
  def self.search_query(field, values)
    values = Array(values)
    filters = values.one? ? { f: { field => values } } : { f_inclusive: { field => values } }
    { any_assets: "1", search_field: "all_fields" }.merge(filters)
  end
end
