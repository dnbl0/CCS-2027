# frozen_string_literal: true

module NexusCcs
  # University of Melbourne Gen 3 header. Replaces Blacklight's top navbar
  # (config.header_component) and keeps Blacklight's search bar in the band beneath it.
  class HeaderComponent < Blacklight::HeaderComponent
    delegate :search_action_url, to: :helpers

    # The gem's top navbar is replaced by the site header (so it is never rendered),
    # and its light search band by the dark search banner.
    def before_render
      with_search_bar(component: NexusCcs::SearchBannerComponent) unless search_bar
    end

    # Which trail, banner and saved-bar place this page has (PageChrome)
    def chrome
      @chrome ||= PageChrome.for(controller: helpers.controller_name, action: helpers.action_name,
                                 searching: helpers.controller_name == "catalog" && helpers.has_search_parameters?, page: self)
    end

    def breadcrumbs = chrome.breadcrumbs

    # Back to the visitor's last search; with none, the records that have a digital asset as the mosaic (a bare
    # /catalog goes to the home page).
    def results_url
      params = helpers.current_search_session&.query_params.presence
      search_action_url(params || { f: { has_digital_asset: [ "with" ] }, search_field: "all_fields", view: "masonry" })
    end

    # A record page's parent in the trail (docs/ia-audit-handover.md): Browse when the visitor came to it from a Browse page, a collection,
    # a theme or a story on this site (the referrer), else their search results
    BROWSE_REFERRER = %r{\A/(browse|themes|stories)(/|\z)}

    def record_parent
      referrer = URI.parse(helpers.request.referer.to_s) rescue nil
      from_browse = referrer && referrer.host == helpers.request.host && referrer.path.to_s.match?(BROWSE_REFERRER)
      from_browse ? [ I18n.t("browse.title"), helpers.browse_path ] : [ "Search results", results_url ]
    end

    # The trail of a browse page, set by BrowseController as [label, href] pairs
    def browse_trail = helpers.instance_variable_get(:@browse_trail) || []

    def record_title
      document = helpers.instance_variable_get(:@document)
      document ? helpers.document_presenter(document).heading : "Record"
    end

    def audience_links = SiteNavigation::AUDIENCE

    # "2026 | 2027" by the title, only as the /2027 sub site of the 2026 site (SitePrefix): its 2026 link goes to the host's root,
    # outside this app on purpose. At the root of its own host there is no 2026 site beside it, so no switch.
    def site_version_switch
      SiteVersionSwitchComponent.new(current: "2027", url_2026: SitePrefix.root.present? ? "/" : nil, url_2027: SitePrefix.path("/"))
    end

    # The Search collections menu's links: the home page's collections (HomeCollections, the University's listing), in its order, each to
    # what its home page tile opens (its records in the search, or its page on the University's sites: external). Which collections have
    # records comes from the kept list only (Categories.kept_values), so the header still asks Solr nothing; before anything is kept (a
    # cold start, until the cache warmer has loaded /browse) a collection opens its University page.
    CollectionLink = Data.define(:label, :href, :external)
    def collection_links
      @collection_links ||= begin
        with_records = Categories.kept_values(Categories.find("collections")).to_a.to_set { |row| row["value"] }
        HomeCollections.museums.map do |item|
          href = HomeCollections.path(item, helpers, with_records: with_records)
          CollectionLink.new(item.title, href, HomeCollections.external?(href))
        end
      end
    end

    def with_images_path = helpers.search_action_path(f: { has_digital_asset: [ "with" ] }, search_field: "all_fields")

    def help_links
      HelpTopic.all.map { |topic| SiteNavigation::Link.new(topic.title, topic.path(helpers)) }
    end

    def help_home = SiteNavigation::Link.new(SiteNavigation::HELP_HOME_LABEL, helpers.help_path)

    # The visitor's own pages, Blacklight's: saved records, lists, saved searches and the search history. The first three
    # are hidden while config.x.saved_records is off (config/application.rb).
    def saved_links
      links = []
      if Rails.configuration.x.saved_records
        links << SiteNavigation::Link.new(I18n.t("nexus_ccs.saved.list_title"), helpers.bookmarks_path)
        links << SiteNavigation::Link.new(I18n.t("nexus_ccs.lists.title"), helpers.lists_path)
        links << SiteNavigation::Link.new(I18n.t("nexus_ccs.saved_searches.title"), helpers.saved_searches_path)
      end
      links << SiteNavigation::Link.new(I18n.t("nexus_ccs.search_history.title"), helpers.search_history_page_path)
      links << SiteNavigation::Link.new(I18n.t("nexus_ccs.compare.menu"), helpers.compare_path) # reachable again once items are added
      # How Save, lists and shared galleries work: a short explainer on the lists page
      links << SiteNavigation::Link.new(I18n.t("nexus_ccs.lists_help.link"), helpers.lists_path(anchor: "how-saving-works")) if Rails.configuration.x.saved_records
      links
    end

    # The Browse menu: every collection in Collections Navigator (Dean, 3 Dec 2026), alphabetically (docs/conventions.md), each opening its
    # records in the search (BrowseHubs.query), as the home page's tiles do. The list is the kept category list (Categories.kept_values),
    # so the header still asks Solr nothing; before anything is kept (a cold start) the menu has its title link only. A value that is not a
    # collection ("[other]") is left out, as on the home page (config/explore_kinds.yml), and a collection the home page names otherwise
    # is named as there ("University Art Collection" is the University of Melbourne Art Collection).
    def browse_collection_links
      @browse_collection_links ||= begin
        hidden = ExploreEntryPoints.config.dig("collections", "hide").to_a
        titles = HomeCollections.museums.to_h { |item| [ item.value, item.title ] }
        Categories.kept_values(Categories.find("collections")).to_a.map { |row| row["value"].to_s }.reject { |name| hidden.include?(name) }
                  .map { |name| SiteNavigation::Link.new(titles.fetch(name, name), helpers.search_action_path(BrowseHubs.query(BrowseMenu::COLLECTION_FIELD, name))) }
                  .sort_by { |link| I18n.transliterate(link.label).downcase }
      end
    end

    def about = SiteNavigation::Link.new(SiteNavigation::ABOUT_LABEL, helpers.about_path)

    def all_records_path = helpers.search_catalog_path

    # The nav link opens the catalog on the All Fields search; the search form needs the bare path as its action.
    def all_records_link_path = helpers.search_catalog_path(search_field: "all_fields")

    # "<" icon and label of the row that leaves a drilled-in menu section on mobile.
    def back_label
      safe_join([ tag.svg(tag.polyline(points: "15 5 8 12 15 19"), viewBox: "0 0 24 24", aria: { hidden: true }), "Back" ])
    end
  end
end
