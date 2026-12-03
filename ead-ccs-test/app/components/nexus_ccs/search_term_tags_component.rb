# frozen_string_literal: true

module NexusCcs
  # The terms already searched, as removable tags at the start of a search field (Figma "searchBanner" 263:5579, 3 Dec 2026): each tag
  # names its term (shown in capitals, read as typed) and holds a remove button that is a plain link to the same search without it, so it
  # works without JavaScript and keeps the filters, the scope and the view. Each term also goes with the form as terms[], so words typed
  # beside the tags are added to them (CatalogController#combine_search_terms), not put in their place. Used by every search bar of the
  # site that searches the records (TermsSearchBarComponent, the header's phone search).
  #   query:  the search's query (params[:q])
  #   params: the search's other parameters (filters, view), kept by a tag's removal
  #   search_field: the search's scope (All Fields, Title...), kept too
  class SearchTermTagsComponent < ViewComponent::Base
    def initialize(query:, params: {}, search_field: nil)
      @query = query
      @params = params.to_h.with_indifferent_access.except(:q, :page, :terms, :controller, :action)
      @params[:search_field] = search_field if search_field.present?
    end

    def terms = @terms ||= SearchTerms.split(@query)

    def render? = terms.any?

    def remove_path(position) = helpers.search_catalog_path(@params.merge(q: SearchTerms.without(@query, position)))
  end
end
