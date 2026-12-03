# frozen_string_literal: true

module NexusCcs
  # Dark banner under the site header: page title, result summary and the search form.
  # Takes the place of Blacklight's light search band (Blacklight::SearchNavbarComponent).
  class SearchBannerComponent < Blacklight::SearchNavbarComponent
    # The site's search bar: Blacklight's with the terms already searched as removable tags (TermsSearchBarComponent)
    def search_bar_component_class = NexusCcs::TermsSearchBarComponent

    # The gem's default classes size the form with grid columns; the banner sizes it in CSS.
    def search_bar_component
      search_bar_component_class.new(
        url: helpers.search_catalog_path,
        advanced_search_url: advanced_search_url,
        params: helpers.search_state.params_for_search.except(:qt, :view), # a new search opens in the default view
        autocomplete_path: suggest_index_catalog_path,
        classes: %w[search-query-form search-banner__form]
      )
    end

    # The "Advanced search" link goes to Blacklight's own, unmodified advanced search page. The current query
    # becomes the first row's "all fields" clause, so opening it does not look like starting over.
    def advanced_search_url
      state = helpers.search_state.params_for_search.except(:qt, :page, :action, :controller).to_h.with_indifferent_access
      if state[:clause].blank? && state[:q].present?
        state[:clause] = { "0" => { field: "all_fields", query: state.delete(:q) } }
      end
      helpers.advanced_search_catalog_path(state)
    end

    def controllers
      { controller: "select-dropdown", "select-dropdown-selector-value": "select.search-field" }
    end

    # The filters applied, in their own band under the banner: on a results page that found something and has a filter applied (the
    # empty page has its own Filters row, catalog/_zero_results; the Digital asset switch is not one)
    def applied_params?
      response = helpers.instance_variable_get(:@response)
      helpers.controller_name == "catalog" && helpers.action_name == "index" && response && !response.empty? &&
        helpers.has_search_parameters? && constraints.render?
    end

    def constraints
      @constraints ||= NexusCcs::ConstraintsComponent.new(search_state: helpers.search_state, inline: true)
    end

    # A search that found nothing: the band is the static site's no-results search (Figma "section/no-results"), light grey
    # with only the form; no title and no count
    def no_results?
      response = helpers.instance_variable_get(:@response)
      return false unless response && helpers.controller_name == "catalog" && helpers.action_name == "index"

      response.total.to_i.zero? && helpers.has_search_parameters?
    end

    # With a query: "1–40 of 385 search results for TERM" (the records on this page, the whole count, then the query in bold; Dean,
    # 3 Dec 2026: the filter band no longer shows the count). Without one: the number of records, as before.
    def summary
      response = helpers.instance_variable_get(:@response)
      total = response&.total
      return if total.nil? || !helpers.has_search_parameters?

      query = helpers.params[:q].presence
      return "#{helpers.number_with_delimiter(total)} #{"result".pluralize(total)}" unless query

      first = response.start.to_i + 1
      last = response.start.to_i + Array(response.docs).size
      range = total.zero? ? "0" : "#{helpers.number_with_delimiter(first)}–#{helpers.number_with_delimiter(last)}"
      t("nexus_ccs.search_banner.results_for_html", range: range, total: helpers.number_with_delimiter(total), query: query)
    end
  end
end
