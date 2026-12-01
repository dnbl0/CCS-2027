# frozen_string_literal: true

# The empty results page (catalog/_zero_results) and the "Why am I seeing these results?" counts (SearchService) ask whether
# a search has filters: the page then lists them as pills that each take one off.
module ZeroResults
  FILTER_PARAMS = %w[f f_inclusive range].freeze

  # params: the search state's parameters (string keys)
  def self.filtered?(params) = FILTER_PARAMS.any? { |key| params[key].present? }
end
