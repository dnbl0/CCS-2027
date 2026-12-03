# frozen_string_literal: true

module NexusCcs
  # The filters applied, after Blacklight's demo: "FILTERS", each filter value as a removable pill of its own showing its filter's name
  # and the value, then "Clear filters" (Dean, 3 Dec 2026: no count, label styled as the no-results page's "Filters"). It renders only
  # when a filter is applied, in the band under the search banner (SearchBannerComponent), so Blacklight's own copy in the page header,
  # which builds this component without `inline:`, renders nothing. The words searched for are not a pill: they are the search banner's removable tags. "With a digital asset" is not a pill
  # here: it is the switch beside sort (NexusCcs::DigitalAssetSwitchComponent).
  # With filters_only: (a search that found nothing, catalog/_zero_results) it is the static site's "Filters" row: the filters
  # alone, after a "Filters" label, with no count; the words are in the search box above.
  class ConstraintsComponent < Blacklight::ConstraintsComponent
    FILTERS_LABEL_ID = "no-results-filters-label"
    APPLIED_LABEL_ID = "applied-filters-label"

    def initialize(search_state:, inline: false, filters_only: false, **)
      classes = filters_only ? "constraints-container no-results__filters" : "constraints-container"
      super(search_state: search_state, start_over_component: nil, classes: classes, **)
      @inline = inline || filters_only
      @filters_only = filters_only
    end

    # Nothing to show without a filter: the words searched for are the banner's tags and the count is in the banner
    def render?
      @inline && (@filters_only || pills?)
    end

    def wrapper_attributes
      { id: @id, class: @classes, role: "group", "aria-labelledby": @filters_only ? FILTERS_LABEL_ID : APPLIED_LABEL_ID }
    end

    # "Clear filters": the same search with the filters taken off, the words kept; the sidebar's Clear filters goes to the same place
    def start_over_path = ClearFilters.path(helpers)

    # Something to show as a pill: an Advanced search row, or a filter other than the Digital asset switch (the words searched for are
    # the banner's tags)
    def pills?
      @search_state.clause_params.present? || filters?
    end

    # A filter other than the Digital asset switch: what Clear filters takes off (an Advanced search row is words, so it stays)
    def filters?
      @search_state.filters.any? { |facet| facet.key != DigitalAssetSwitch::FIELD && facet.values.any?(&:present?) }
    end

    private

    # Blacklight shows an "any of" filter (f_inclusive: two or more values chosen in one multi-select filter) as one pill,
    # "A OR B", whose ✕ takes them all off. For a filter whose values are alternatives (InclusiveFilterField) each value is a
    # pill of its own, removed on its own: the remove link comes from InclusiveFilterField#remove, which keeps the other values.
    # Any other "any of" filter keeps Blacklight's single pill, as its filter field cannot take off one value of the group.
    def constraint_presenters
      return to_enum(:constraint_presenters) unless block_given?

      @search_state.filters.each do |facet|
        # On the results page "With a digital asset" is the switch beside sort, not a pill; on the empty page (filters_only),
        # which has no toolbar, its pill is the way to take it off
        next if facet.key == DigitalAssetSwitch::FIELD && !@filters_only

        facet_field_presenter = helpers.facet_field_presenter(facet.config, {})
        facet.each_value do |value|
          next if value.blank?

          if !value.is_a?(Array)
            yield facet_constraint_presenter(facet_field_presenter, facet.config, value)
          elsif facet.config.filter_class == InclusiveFilterField
            value.compact_blank.each { |one| yield facet_constraint_presenter(facet_field_presenter, facet.config, one) }
          elsif value.any?(&:present?)
            yield inclusive_facet_constraint_presenter(facet_field_presenter, facet.config, value, facet.key)
          end
        end
      end
    end
  end
end
