# frozen_string_literal: true

module NexusCcs
  # Every search bar of the site that searches the records (the search banner's, the home hero's, the sticky strip's): Blacklight's own
  # search bar (query, scope menu, search button, suggestions as you type, "Advanced search") with the terms already searched as
  # removable tags at the start of the field (SearchTermTagsComponent; Figma "searchBanner" 263:5579, 3 Dec 2026). With tags the field
  # is empty and asks for words to add, which broaden the search (SearchTerms); with none it is the plain search box.
  class TermsSearchBarComponent < Blacklight::SearchBarComponent
    def popup_id = "autocomplete-popup"

    # Keeps the Recent searches list's ids apart from another bar's on the same page (RecentSearchesComponent)
    def recent_prefix = "main"

    # The one search landmark of the page needs no name (the sticky strip's second one has its own, SuggestingSearchBarComponent)
    def search_label = nil

    def terms? = SearchTerms.split(@q).any?

    def field_value = terms? ? "" : @q

    def placeholder = terms? ? I18n.t("nexus_ccs.search_terms.add_placeholder") : scoped_t("search.placeholder")
  end
end
