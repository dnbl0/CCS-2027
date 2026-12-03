# frozen_string_literal: true

module NexusCcs
  # "Clear filters", wherever it is offered (the filter band's ConstraintsComponent and the sidebar's FilterSidebarComponent): the same
  # search (words, search field, sort, view) with every filter taken off. The Digital asset switch is a setting like sort, so it stays
  # as it was (DigitalAssetSwitch.keep); off keeps the any_assets marker. One rule, so the two links with one name go to one place.
  module ClearFilters
    def self.path(helpers)
      params = helpers.search_state.params_for_search.to_h.deep_stringify_keys
      helpers.search_action_path(DigitalAssetSwitch.keep(params.except("f", "f_inclusive", "range", "page"), from: params))
    end
  end
end
