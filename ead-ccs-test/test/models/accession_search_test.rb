require "test_helper"

# CCS-561: searching by accession number. What the visitor types becomes term / prefix queries on accession_number_ssim, the whole
# number first (the same design as the 2026 site's). No Solr needed.
class AccessionSearchTest < ActiveSupport::TestCase
  FIELD = "accession_number_ssim"

  # The index's numbers hold underscores (A1999_04_001), commas (SL1 MG4/32, SL1 MG4/33, SL1 MG4/34), colons (MG2/8-2-1:1,2),
  # brackets (MG C2/BOR-5-1(Q)), slashes and spaces
  test "the number is looked for exactly as typed, punctuation and all, ranked above everything else" do
    [ "A1999_04_001", "SL1 MG4/32, SL1 MG4/33, SL1 MG4/34", "MG2/8-2-1:1,2", "MG C2/BOR-5-1(Q)", "SL1 MG1/22d*merge" ].each do |number|
      whole = AccessionSearch.clause(number).dig(:bool, :should).first

      assert_equal AccessionSearch::WHOLE_BOOST, whole.dig(:boost, :b)
      assert_includes whole.dig(:boost, :query, :bool, :should), term(number), number
    end
  end

  test "the number is tried as typed, in capitals and in small letters" do
    queries = whole_queries("01.0796A")

    assert_includes queries, term("01.0796A")
    assert_includes queries, term("01.0796a")
    assert_includes whole_queries("mhm00033"), term("MHM00033")
  end

  test "a number of four or more characters with a digit also finds the numbers that begin with it; a shorter one only itself" do
    assert_includes whole_queries("1982.0016"), prefix("1982.0016")
    assert_includes whole_queries("MHM0"), prefix("MHM0")
    [ "2", "B", "TC", "MG1", "ABCDE" ].each do |short|
      assert whole_queries(short).none? { |query| query.key?(:prefix) }, "#{short} never finds every number beginning with it"
    end
  end

  test "each word is also looked for, so several numbers can be typed at once (as the search box's tags send them)" do
    should = all_queries("1982.0016 MHM00033, HFA2094 OR 516-102471")

    [ "1982.0016", "MHM00033", "HFA2094", "516-102471" ].each do |word|
      assert_includes should, term(word)
      assert_includes should, prefix(word)
    end
    assert_not_includes should, term("OR"), "the search tips' OR joins numbers"
  end

  test "each of the search box's tags is a whole number of its own, ranked first" do
    queries = whole_queries("(TC 2011.0341.000.000) OR MHM00033")

    assert_includes queries, term("TC 2011.0341.000.000")
    assert_includes queries, term("MHM00033")
  end

  test "a lone short word of a number, such as TC or 2, is only ever an exact match" do
    should = AccessionSearch.clause("TC 2011.0341.000.000").dig(:bool, :should)
    assert_includes should, term("TC")
    assert_not_includes should, prefix("TC"), "TC alone would find every TC number"

    should = AccessionSearch.clause("EMG5/17-4-1:1,2").dig(:bool, :should)
    assert_not_includes should, prefix("2"), "2 alone would find thousands"
  end

  test "spaces are squeezed, quotes and a trailing * are taken off, and nothing searchable means no query" do
    assert_includes whole_queries(%(  "TC   2011.0341.000.000"  )), term("TC 2011.0341.000.000")
    assert_includes whole_queries("1982.0016*"), prefix("1982.0016")
    assert_nil AccessionSearch.clause("   ")
    assert_nil AccessionSearch.clause(%("**"))
  end

  test "however much is typed, a search looks for at most MAX_LENGTH characters and MAX_WORDS words" do
    typed = (1..80).map { |n| "N#{n}" }.join(" ")
    should = AccessionSearch.clause(typed).dig(:bool, :should)

    assert_operator whole_queries(typed).first.dig(:term, :v).length, :<=, AccessionSearch::MAX_LENGTH
    assert_operator should.drop(1).count { |query| query.key?(:term) }, :<=, AccessionSearch::MAX_WORDS * 3
  end

  test "the search box's query goes to Solr as JSON term / prefix queries, never as q" do
    solr = SearchBuilder.new(CatalogController.new).with(q: "MHM00033", search_field: "accession").to_h

    assert_equal "lucene", solr[:defType]
    assert_nil solr[:q]
    assert_includes solr.dig(:json, :query, :bool, :must, 0, :bool, :should, 0, :boost, :query, :bool, :should), term("MHM00033")
  end

  test "words with nothing searchable in them find nothing, rather than every record" do
    assert_equal "-*:*", SearchBuilder.new(CatalogController.new).with(q: "***", search_field: "accession").to_h[:q]
  end

  test "the search rules keep every character of an Accession number search, and only there" do
    assert_equal "A1999_04_001 MG2/8-2-1:1,2 (Q)", QueryRules.clean(" A1999_04_001  MG2/8-2-1:1,2 (Q)", literal: true)
    assert_equal "2017 19 1 1", QueryRules.clean("2017/19/1/1")
  end

  private

  def term(value) = { term: { f: FIELD, v: value } }
  def prefix(value) = { prefix: { f: FIELD, v: value } }
  def whole_queries(text) = AccessionSearch.clause(text).dig(:bool, :should, 0, :boost, :query, :bool, :should)
  def all_queries(text) = whole_queries(text) + AccessionSearch.clause(text).dig(:bool, :should).drop(1)
end
