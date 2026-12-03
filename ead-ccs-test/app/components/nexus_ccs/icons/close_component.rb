# frozen_string_literal: true

module NexusCcs
  module Icons
    # The site's one X (Dean, 3 Dec 2026): the design's close icon, from the search banner's tags (Figma 263:5579). Every control that
    # removes or closes something draws it: search-term tags, the search overlay, the phone filter drawer and menu, and, through
    # Blacklight::Icons::RemoveComponent (config/initializers/icons.rb), the filter pills and the sidebar's chosen values. The dialogs'
    # Close buttons draw it as a CSS mask (components/modal.css). It takes the colour of its control (currentColor).
    class CloseComponent < Blacklight::Icons::IconComponent
      PATH = "M8.4 17 7 15.6l3.6-3.6L7 8.425l1.4-1.4 3.6 3.6 3.575-3.6 1.4 1.4-3.6 3.575 3.6 3.6-1.4 1.4-3.575-3.6L8.4 17Z"

      self.svg = <<~SVG
        <svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 24" width="24" height="24" fill="currentColor" aria-hidden="true" focusable="false"><path d="#{PATH}"/></svg>
      SVG
    end
  end
end
