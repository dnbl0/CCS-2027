# frozen_string_literal: true

module NexusCcs
  # The "With a digital asset" switch at the top of the results, before sort (DigitalAssetSwitch). Like the Open licence switch
  # (FreeReuseSwitchComponent) it is a small GET form: a button with role "switch" that sends the same search with the switch
  # the other way, so it works without JavaScript, answers to Space and Enter, and tells a screen reader its state.
  # Registered as a results collection tool (CatalogController).
  class DigitalAssetSwitchComponent < Blacklight::Component
    HINT_ID = "digital-asset-switch-hint"

    def initialize(**); end

    def query = helpers.search_state.params_for_search.except(:action, :controller).to_h.deep_stringify_keys

    def on? = DigitalAssetSwitch.on?(query)

    def toggled_params = on? ? DigitalAssetSwitch.off(query) : DigitalAssetSwitch.on(query)
  end
end
