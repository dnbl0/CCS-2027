# frozen_string_literal: true

module Browse
  # What a browse page tells search engines (PageMeta draws it): the meta description, whether to ask for it not to be indexed,
  # which query parameters belong in the canonical address, and the JSON-LD. Conservative on purpose: names, counts and links
  # only, never an image, a record's title or anything of a withheld record.
  #
  #   description   one sentence
  #   thin          a page too small to be worth indexing (fewer than MIN_INDEXED_RECORDS records)
  #   about         the thing the page is about, as a schema.org hash without @context, or nil
  #   keep_params   the query parameters that make a different page (the letter of a hub, the page of records)
  Meta = Data.define(:name, :description, :thin, :about, :keep_params, :parents) do
    # The index pages of BrowseController: /browse and /browse/:slug
    def self.index = new(I18n.t("browse.title"), I18n.t("browse.description"), false, nil, [], [])

    def self.hub(hub)
      new(hub.title, "#{hub.intro} #{I18n.t('browse.hub_description')}", false, nil, %w[letter page], [ [ I18n.t("browse.title"), SitePrefix.path("/browse") ] ])
    end

    def thin? = thin

    def json_ld(base_url, url)
      page = { "@context" => "https://schema.org", "@type" => "CollectionPage", "name" => name, "url" => url, "description" => description,
               "isPartOf" => { "@type" => "WebSite", "name" => StructuredData::SITE_NAME, "url" => "#{base_url}/" },
               "publisher" => StructuredData::PUBLISHER }
      if about
        page["about"] = about
        page["about"] = about.merge("inDefinedTermSet" => "#{base_url}#{parents.last.last}") if about["@type"] == "DefinedTerm" && parents.any?
      end
      page["breadcrumb"] = breadcrumb(base_url, url)
      [ page ]
    end

    private

    def breadcrumb(base_url, url)
      items = parents.map { |label, path| [ label, "#{base_url}#{path}" ] } << [ name, url ]
      { "@type" => "BreadcrumbList",
        "itemListElement" => items.each_with_index.map { |(label, href), index| { "@type" => "ListItem", "position" => index + 1, "name" => label, "item" => href } } }
    end
  end
end
