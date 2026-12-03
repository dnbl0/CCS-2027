# frozen_string_literal: true

module Browse
  # The Browse pages that go in the sitemap: /browse and its collections and named collections pages (DiscoverySitemap lists each
  # collection's own page). Worked out when asked, not when the class loads: the routes may not be drawn yet.
  module SitemapPaths
    def self.hub_paths = [ SitePrefix.path("/browse") ] + BrowseHubs.all.map(&:path)

    def self.paths = hub_paths
  end
end
