# frozen_string_literal: true

module NexusCcs
  # "Recent searches": a button beside the search bar's "Advanced search" link that opens the last few terms the visitor searched,
  # so a past search can be run again from wherever they search (the banner, the home hero, the sticky strip) without opening the
  # Search History page (CCS-206: "use the past search terms"). Each term runs the whole search it was made with. Draws nothing
  # until the visitor has searched. A disclosure, not a combobox: the list is real links in the page, linked to its button by
  # aria-controls, so it works with a keyboard, touch and a screen reader. Behaviour: controllers/help_tip_controller.js (the
  # site's one toggle-and-escape controller). Look: components/recent_searches.css.
  class RecentSearchesComponent < ViewComponent::Base
    # prefix keeps ids apart when two bars share a page (the banner's and the sticky strip's)
    def initialize(prefix: "recent")
      @prefix = prefix
    end

    attr_reader :prefix

    def panel_id = "#{prefix}-searches-panel"
    def heading_id = "#{prefix}-searches-heading"

    def searches
      @searches ||= begin
        ids = Array(helpers.session[:history])
        found = ids.empty? ? [] : Search.where(id: ids).order(updated_at: :desc).to_a
        SearchHistoryDays.recent_terms(SearchHistoryDays.without_redirected(found))
      end
    end

    def render? = searches.any?

    def term(search) = SearchHistoryDays.term(search)

    def when(search) = SearchHistoryDays.label(search.updated_at.in_time_zone.to_date, Time.zone.today)

    def search_path(search) = helpers.search_action_path(helpers.search_state.reset(search.query_params).to_hash)
  end
end
