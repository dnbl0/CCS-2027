# frozen_string_literal: true

# Blacklight's search service plus two additional behaviours:
# - when a search returns nothing offers a spelling collation, run the search again with the collation
#   and mark the response so the view can explain the substitution. (From CCS-123)
#   Solr does the heavy lifting. See spellcheck.maxCollationTries in solrconfig.xml
# - when a search with filters finds a few records, count what each filter on its own is hiding (ResultsDiagnostics), for
#   the "Why am I seeing these results?" panel (CCS-43). One more request per filter, only on those pages. A search that
#   found nothing makes no extra request: its page lists the filters as pills, without counts (catalog/_zero_results).
#
# Wired up as CatalogController.search_service_class, which is a class_attribute
# from Blacklight::Searchable rather than a blacklight_config property.
class SearchService < Blacklight::SearchService
  def search_results
    response = super
    correction = SpellingCorrection.from(search_state.query_param, response, method(:near_hits))
    response = retry_with(correction) || response if correction
    count_filter_removals(response)
  end

  private

  # One rows=0 request per filter (at most MAX_REMOVALS), each for the search without that filter
  def count_filter_removals(response)
    params = search_state.to_hash
    return response unless ResultsDiagnostics.applies?(total: response.total, params: params) && ZeroResults.filtered?(params)

    removals = ResultsDiagnostics.removals(params, blacklight_config.facet_fields).first(ResultsDiagnostics::MAX_REMOVALS)
    response.extend(ResultsDiagnostics::Response)
    response.filter_removals = removals.map { |removal| removal.with_total(count_for(removal.params)) }
    response
  end

  def count_for(params)
    builder = search_builder.with(search_state.reset(params)).merge(rows: 0, facet: false, stats: false, spellcheck: false)
    repository.search(params: builder).total
  end

  # How many records hold a spelling collation's words within a few words of each other (one rows=0 request per collation of
  # several words, made only on an empty page Solr offered collations for; SpellingCorrection.best_collation, CCS-292)
  def near_hits(collation)
    state = search_state.reset(search_state.params.merge(q: %("#{collation.delete('"')}"~3)))
    repository.search(params: search_builder.with(state).merge(rows: 0, facet: false, stats: false, spellcheck: false, hl: false)).total
  end

  # This mirrors Blacklight::SearchService#search_results rather than calling
  # it. Going back through search_state.reset keeps the retry on our own
  # SearchBuilder. Returns nil if the collation finds nothing after all, so the
  # caller can keep the original response.
  def retry_with(correction)
    state = search_state.reset(search_state.params.merge(q: correction.corrected))
    builder = search_builder.with(state)
    builder.page = state.page
    builder.rows = state.per_page

    corrected = repository.search(params: builder)
    return if corrected.documents.empty?

    corrected.extend(SpellingCorrection::Response)
    corrected.spelling_correction = correction
    corrected
  end
end
