# frozen_string_literal: true

# Searching by accession number (CCS-561): the "Accession number" choice of the search box's field menu and its row in the
# Advanced search form. A record is found when its accession number (accession_number_ssim, a string field) is the number typed or
# begins with it, so "1982.0016" finds 1982.0016.000.A.000.B and the other parts of that object (the parent / child records the
# collections team asked for), and "MHM00033" finds that one record. The number with the most exact match comes first: a term query
# scores above a prefix query, which Solr scores as a constant.
#
# The accession numbers in the index look like 1995.0210.000.000 (Art), 00.0001 (Grainger), MHM00033 (Medical History),
# 516-102471 (Anatomy) and HFA2094 (Dental), so a number is made of letters, digits, dots, hyphens and slashes. Several numbers may
# be typed at once (separated by spaces, commas or semicolons, or as the search box's tags joined with OR): a record matching any of
# them is found. The numbers reach Solr only as JSON values of term and prefix queries, never as query syntax.
module AccessionSearch
  KEY = "accession"
  FIELD = "accession_number_ssim"
  # The most numbers one search looks for; the rest are ignored
  MAX_NUMBERS = 20
  MAX_LENGTH = 60

  module_function

  # The numbers in what the visitor typed: each one cleaned to the characters an accession number has
  def numbers(text)
    SearchTerms.split(text.to_s)
               .flat_map { |term| term.split(/[\s,;]+/) }
               .map { |number| number.gsub(%r{[^\p{L}\p{N}./-]}, "").first(MAX_LENGTH) }
               .reject { |number| number.empty? || !number.match?(/[\p{L}\p{N}]/) }
               .uniq.first(MAX_NUMBERS)
  end

  # The spellings worth trying: as typed and in capitals (the stored numbers are in capitals: MHM, HFA, .A.000.B)
  def variants(number) = [ number, number.upcase ].uniq

  # The query for Solr's JSON query DSL, or nil when nothing like an accession number was typed
  def clause(text)
    found = numbers(text).flat_map { |number| variants(number) }
    return if found.empty?

    { bool: { should: found.flat_map { |value| [ { term: { f: FIELD, v: value } }, { prefix: { f: FIELD, v: value } } ] } } }
  end

  # Blacklight's query builder for the search field (SearchBuilder#add_query_to_solr): the visitor's words become a JSON term /
  # prefix query, never q, so no word is read as syntax and no synonym, minimum match or spelling check applies. Words with
  # nothing like a number in them find no records.
  def build_query(builder, _field, solr_parameters)
    clause = clause(builder.search_state.query_param)
    settings = { defType: "lucene", spellcheck: "false" }
    return [ "-*:*", settings ] unless clause

    solr_parameters.append_boolean_query(:must, clause)
    [ nil, settings ]
  end

  # Is this the Accession number search of the search box? params: request parameters, or a query Hash with string keys
  def search?(params) = (params[:search_field] || params["search_field"]).to_s == KEY
end
