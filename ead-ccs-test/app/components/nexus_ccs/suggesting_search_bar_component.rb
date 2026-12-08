# frozen_string_literal: true

module NexusCcs
  # The sticky strip's search bar: the same bar as the banner's (TermsSearchBarComponent, its template too) with its own suggestion list
  # id, so the two bars on one page do not repeat "autocomplete-popup", and its own landmark name.
  class SuggestingSearchBarComponent < TermsSearchBarComponent
    POPUP_ID = "sticky-autocomplete-popup"

    def popup_id = POPUP_ID

    def recent_prefix = "sticky"

    # A second search landmark on the page (the banner has one): its own name tells them apart. The gem's form carries
    # role="search" too; here the <search> element is the one landmark, so the pair does not nest two of the same name.
    def search_label = "Quick search"
  end
end
