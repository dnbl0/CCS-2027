# frozen_string_literal: true

# Searching by accession number: the "Accession number" choice of the search box's field menu and its row in the Advanced
# search form (CCS-561; the project team's decision of 2026-12-04, the same design as the 2026 site's). All Fields searching
# is unchanged.
#
# Accession numbers hold almost any character: 1995.0210.000.000, MHM00033, 2017/19/1/1, A1999_04_001, MG2/8-2-1:1,2,
# MG C2/BOR-5-1(Q), TC 2011.0341.000.000, even "SL1 MG4/32, SL1 MG4/33, SL1 MG4/34" (one number). So what the visitor
# typed is looked for whole and exactly as typed (as typed, in capitals and in small letters), boosted so that record
# always comes first; each of the search box's tags (terms joined with OR, SearchTerms) is a number of its own. Then, so
# several numbers can be typed at once, each word between spaces, commas and semicolons is looked for too. A number or word of four or more characters with a digit
# also finds the numbers that begin with it ("1982.0016" finds 1982.0016.000.A.000.B, the other parts of that object); a
# shorter one ("2", "B", "TC", "MG1") only itself, so it never finds thousands. Everything reaches Solr only as the literal
# value of a term or prefix query, never as query syntax, so no character has to be removed.
module AccessionSearch
  KEY = "accession"
  FIELD = "accession_number_ssim"
  # The longest number in the index has 34 characters
  MAX_LENGTH = 60
  # The most words of a search looked for one by one; the rest are ignored
  MAX_WORDS = 20
  # How far the whole number ranks above its words: a term query scores in the single figures, a prefix query 1
  WHOLE_BOOST = "100"
  # Words of the search tips that join numbers rather than being one
  JOINING_WORDS = %w[OR AND NOT].freeze

  module_function

  # The query for Solr's JSON query DSL, or nil when nothing searchable was typed
  def clause(text)
    found = numbers(text)
    return if found.empty?

    whole = { boost: { query: { bool: { should: found.flat_map { |number| matches(number) } } }, b: WHOLE_BOOST } }
    { bool: { should: [ whole ] + (words(found) - found).flat_map { |word| matches(word) } } }
  end

  # The numbers typed, each whole: each of the search box's terms (SearchTerms: the parts joined by OR, unwrapped)
  def numbers(text) = SearchTerms.split(text.to_s).map { |term| tidy(term) }.reject(&:empty?).uniq.first(MAX_WORDS)

  # What was typed, as a number: spaces squeezed, quotes and a trailing * (the "begins with" habit) taken off
  def tidy(text) = text.to_s.delete(%("“”)).squish.first(MAX_LENGTH).sub(/\*+\z/, "").strip

  # The words of the numbers, when there is more than one
  def words(numbers)
    found = numbers.flat_map { |number| number.split(/[\s,;]+/) }.reject { |word| word.empty? || JOINING_WORDS.include?(word) }.uniq
    found.size > 1 ? found.first(MAX_WORDS) : []
  end

  # The queries for one number or word: exactly, and by its start when that start is long enough to mean something
  def matches(value)
    spellings = [ value, value.upcase, value.downcase ].uniq
    spellings.map { |spelling| term(spelling) } + (prefix?(value) ? spellings.map { |spelling| prefix(spelling) } : [])
  end

  def prefix?(value) = value.length >= 4 && value.match?(/\p{N}/)
  def term(value) = { term: { f: FIELD, v: value } }
  def prefix(value) = { prefix: { f: FIELD, v: value } }

  # Blacklight's query builder for the search field (SearchBuilder#add_query_to_solr): the visitor's words become JSON term
  # / prefix queries, never q, so no word is read as syntax and no synonym, minimum match or spelling check applies.
  def build_query(builder, _field, solr_parameters)
    clause = clause(builder.search_state.query_param)
    settings = { defType: "lucene", spellcheck: "false" }
    return [ "-*:*", settings ] unless clause

    solr_parameters.append_boolean_query(:must, clause)
    [ nil, settings ]
  end

  # Is this field name the Accession number field?
  def field?(name) = name.to_s == KEY

  # Is this an Accession number search of the search box? params: request parameters, or a query Hash with string keys
  def search?(params) = field?(params[:search_field] || params["search_field"])
end
