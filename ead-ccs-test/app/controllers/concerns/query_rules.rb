# Rules for the text a visitor types in the search box (CCS-33):
#   - at most 255 characters;
#   - no special characters: only letters, digits, spaces and the few characters needed for exact
#     phrases and Boolean searches (CCS-34: quotes and parentheses) and for real names and titles
#     (apostrophe, comma, full stop, hyphen, ampersand) are kept. A + is kept only at the start of a term ("+skull" makes
#     the term required, as the Advanced search tips promise); anywhere else it is replaced by a space, like everything
#     else (such as * : [ ] { } ! ~ ^ \ | / < >) that is Solr query syntax ("red+blue" searches for red blue);
#   - a blank search is allowed and returns every record.
# If characters were removed the visitor is told; if nothing searchable is left they are asked for a valid search.
module QueryRules
  extend ActiveSupport::Concern

  MAX_LENGTH = 255
  # What is not allowed: any character outside the list, and a + that is not the start of a term (it follows a
  # character that is not a space or "(", or it is followed by a space, another + or the end).
  LONE_PLUS = /(?<=[^\s(])\+|\+(?=[\s+]|\z)/
  ALLOWED = /[^\p{L}\p{M}\p{N}\s"'’“”().,&+-]|#{LONE_PLUS}/
  # An Accession number search also keeps the slash (2017/19/1/1): its words never reach Solr as syntax (AccessionSearch)
  ALLOWED_IN_ACCESSION = %r{[^\p{L}\p{M}\p{N}\s"'’“”().,&+/-]|#{LONE_PLUS}}
  INVALID_MESSAGE = "Please enter a valid search string.".freeze
  REMOVED_MESSAGE = "Special characters can't be used in a search, so they were removed from your search.".freeze

  # Pure function so it can be tested without a request: returns the cleaned text. accession: an Accession number search
  def self.clean(text, accession: false)
    text.to_s.first(MAX_LENGTH).gsub(accession ? ALLOWED_IN_ACCESSION : ALLOWED, " ").squish
  end

  included do
    prepend_before_action :apply_query_rules
  end

  private

  def apply_query_rules
    return unless request.get? || request.head?

    drop_clauses_for_unknown_fields

    cleaned = apply_query_rule_to(params, :q, accession: AccessionSearch.search?(params))
    if params[:clause].respond_to?(:each_value)
      params[:clause].each_value { |clause| cleaned &&= apply_query_rule_to(clause, :query, accession: clause[:field].to_s == AccessionSearch::KEY) }
    end
    return if cleaned

    respond_to do |format|
      format.json { render json: { error: INVALID_MESSAGE }, status: :unprocessable_content }
      format.any { redirect_to root_path, alert: INVALID_MESSAGE }
    end
  end

  # An advanced search row for a field this site does not search (an old link, or a hand-edited address) is ignored: the
  # constraints under the results are drawn from the field's label, which does not exist.
  def drop_clauses_for_unknown_fields
    return unless params[:clause].respond_to?(:each_pair)

    known = blacklight_config.search_fields.keys
    params[:clause].each_pair.to_a.each do |key, clause|
      params[:clause].delete(key) unless clause.respond_to?(:[]) && !clause.is_a?(String) && known.include?(clause[:field].to_s)
    end
  end

  # Cleans params[key] in place. Returns false when the visitor typed something but nothing searchable is left.
  def apply_query_rule_to(holder, key, accession: false)
    original = holder[key]
    return true unless original.is_a?(String) && original.present?

    cleaned = QueryRules.clean(original, accession:)
    return false if cleaned.empty? && original.strip.present?

    holder[key] = cleaned
    flash.now[:notice] = REMOVED_MESSAGE if cleaned != original.squish.first(MAX_LENGTH) && !flash.now[:notice]
    true
  end
end
