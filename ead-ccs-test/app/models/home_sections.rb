# frozen_string_literal: true

# The tile the site's card layouts draw (MosaicComponent, StackComponent, ClusterComponent; TilesHelper builds them). The home page's
# record types and places that once used it were removed on 3 Dec 2026 (no approved Jira ticket).
module HomeSections
  # fallback: a picture to show if `image` will not load (a story's own picture, from a site that may refuse it: its record's), or nil
  Tile = Data.define(:title, :text, :path, :image, :lead, :cta, :external, :width, :height, :fallback) do
    def initialize(fallback: nil, **) = super
  end
end
