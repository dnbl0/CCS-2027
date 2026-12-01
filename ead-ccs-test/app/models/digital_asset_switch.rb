# frozen_string_literal: true

# "With a digital asset" as an on/off switch at the top of the results, beside sort and per page (CCS-Static, 1 Dec 2026:
# a selection at the top, simple and clear, that "Clear filters" leaves alone). The address is unchanged: on is the default
# filter f[has_digital_asset][]=with (SearchDefaults); off is that filter taken off with the any_assets marker
# (DigitalAssetFilterField), so the default does not come back. query: a search's parameters (string keys).
module DigitalAssetSwitch
  FIELD = SearchDefaults::DIGITAL_ASSET_FIELD
  ON = "with"
  MARKER = DigitalAssetFilterField::ANY_ASSETS_PARAM

  def self.on?(query) = Array(filters(query)[FIELD]).include?(ON)

  # The same search with the switch on, from its first page
  def self.on(query) = query.except(MARKER, "page").merge("f" => filters(query).merge(FIELD => [ ON ]))

  # The same search with the switch off, from its first page: the other filters stay
  def self.off(query)
    others = filters(query).except(FIELD)
    rest = query.except("f", "page").merge(MARKER => "1")
    others.empty? ? rest : rest.merge("f" => others)
  end

  # `cleared` (the search with every filter taken off) with the Digital asset choice of `from` kept, as sort and per page are
  def self.keep(cleared, from:)
    choice = filters(from)[FIELD]
    choice.present? ? cleared.merge("f" => { FIELD => choice }) : cleared
  end

  def self.filters(query) = query["f"].is_a?(Hash) ? query["f"].to_h : {}
  private_class_method :filters
end
