# frozen_string_literal: true

module NexusCcs
  # The "2026 | 2027" switch by the site title. The 2026 site and the 2027 prototype (the CCS-2027 app, served at /2027 on the same
  # host) link to each other's home page, so stakeholders can move between them. Navigation, so two links in a labelled nav rather
  # than a toggle; the site you are on is aria-current. The same component, with the same markup, is in the 2026 repo (CCS-2026-MVP).
  class SiteVersionSwitchComponent < ViewComponent::Base
    Version = Data.define(:year, :href, :kind, :current)

    # current: "2026" or "2027"; url_2026 / url_2027: each site's home page. Not rendered without both.
    def initialize(current:, url_2026:, url_2027:)
      super()
      @current = current
      @urls = { "2026" => url_2026, "2027" => url_2027 }
    end

    def render? = @urls.values.all?(&:present?)

    # Each link's hidden word makes it make sense on its own ("2026 site", "2027 prototype"), not just a year
    def versions
      [ Version.new("2026", @urls["2026"], "site", @current == "2026"), Version.new("2027", @urls["2027"], "prototype", @current == "2027") ]
    end
  end
end
