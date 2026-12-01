# Overrides the gem's BlacklightHelper (which only includes Blacklight::BlacklightHelperBehavior,
# the module that supplies the layout helpers).
module BlacklightHelper
  include Blacklight::BlacklightHelperBehavior

  # Search results use the full width of the window (fluid and responsive); other pages keep
  # Blacklight's fixed-width container.
  # How many filters (facets, not values) the search has applied: "Search filters (2)".
  def applied_filter_count
    # "With a digital asset" is a setting (the switch at the top of the results, DigitalAssetSwitch), not counted as a filter
    search_state.filters.count { |filter| filter.key != DigitalAssetSwitch::FIELD && filter.values.any? }
  end

  def container_classes
    page = controller_name == "catalog" && (action_name == "show" || (action_name == "index" && has_search_parameters?))
    blacklight_config.full_width_layout || page ? "container-fluid" : "container"
  end
end
