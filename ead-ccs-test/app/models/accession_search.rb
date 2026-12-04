# frozen_string_literal: true

# Searching by accession number (CCS-561): the "Accession number" choice of the search box's field menu and its row in the
# Advanced search form. A record is found when its accession number (accession_number_ssim, a string field) is the number typed or
# begins with it, so "1982.0016" finds 1982.0016.000.A.000.B and the other parts of that object (the parent / child records the
# collections team asked for), and "MHM00033" finds that one record. The number with the most exact match comes first: a term query
# scores above a prefix query, which Solr scores as a constant.
#
# The accession numbers in the index look like 1995.0210.000.000 (Art), 00.0001 (Grainger), MHM00033 (Medical History),
# 516-102471 (Anatomy), HFA2094 (Dental), 2017/19/1/1 and TC 2011.0341.000.000, so a number is made of letters, digits, dots,
# hyphens, slashes and spaces. Several numbers may be typed at once (separated by commas or semicolons, or as the search box's tags
# joined with OR): a record matching any of them is found. A number with a space is also tried word by word, exactly (never as a
# start, as "TC" alone would find every TC number), so "MHM00033 HFA2094" still finds both records. The numbers reach Solr only as
# JSON values of term and prefix queries, never as query syntax.
module AccessionSearch
  KEY = "accession"
  FIELD = "accession_number_ssim"
  # The most numbers one search looks for, and the most single words of numbers with a space; the rest are ignored
  MAX_NUMBERS = 20
  MAX_LENGTH = 60
  # Words of the search tips that join numbers rather than being part of one
  JOINING_WORDS = %w[OR AND NOT].freeze

  module_function

  # The numbers in what the visitor typed: each one cleaned to the characters an accession number has
  def numbers(text)
    SearchTerms.split(text.to_s)
               .flat_map { |term| term.split(/[,;]/) }
               .map { |number| number.gsub(%r{[^\p{L}\p{N}./\s-]}, "").squish.first(MAX_LENGTH).strip }
               .select { |number| number.match?(/[\p{L}\p{N}]/) && !JOINING_WORDS.include?(number) }
               .uniq.first(MAX_NUMBERS)
  end

  # The words of a number with a space ("TC 2011.0341.000.000": TC, 2011.0341.000.000); none for a number without one
  def words(number)
    parts = number.split
    parts.size > 1 ? parts.select { |word| word.match?(/[\p{L}\p{N}]/) && !JOINING_WORDS.include?(word) } : []
  end

  # The spellings worth trying: as typed and in capitals (the stored numbers are in capitals: MHM, HFA, .A.000.B)
  def variants(number) = [ number, number.upcase ].uniq

  # The query for Solr's JSON query DSL, or nil when nothing like an accession number was typed
  def clause(text)
    found = numbers(text)
    return if found.empty?

    whole = found.flat_map { |number| variants(number) }.uniq
    exact_words = (found.flat_map { |number| words(number) }.flat_map { |word| variants(word) }.uniq - whole).first(MAX_NUMBERS)
    queries = whole.flat_map { |value| [ term(value), { prefix: { f: FIELD, v: value } } ] } + exact_words.map { |value| term(value) }
    { bool: { should: queries } }
  end

  def term(value) = { term: { f: FIELD, v: value } }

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
