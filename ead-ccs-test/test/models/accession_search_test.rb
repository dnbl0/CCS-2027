require "test_helper"

# CCS-561: searching by accession number. The first tests need no core; the last one asks the Solr core at SOLR_URL.
class AccessionSearchTest < ActiveSupport::TestCase
  test "the numbers typed are found whole, separated by commas, semicolons or the search box's OR" do
    assert_equal %w[1982.0016], AccessionSearch.numbers("1982.0016")
    assert_equal %w[MHM00033 516-102471 HFA2094], AccessionSearch.numbers("MHM00033, 516-102471; HFA2094")
    assert_equal %w[1995.0210 00.0001], AccessionSearch.numbers("1995.0210 OR 00.0001")
  end

  # 7,601 numbers in the index have slashes (2017/19/1/1) and 1,956 have a space (TC 2011.0341.000.000, SL1 MG1/121)
  test "a number keeps its slashes and its spaces" do
    assert_equal [ "2017/19/1/1" ], AccessionSearch.numbers("2017/19/1/1")
    assert_equal [ "TC 2011.0341.000.000" ], AccessionSearch.numbers("  TC   2011.0341.000.000 ")
    assert_equal [ "SL1 MG1/121", "HFA2094" ], AccessionSearch.numbers("SL1 MG1/121, HFA2094")
  end

  test "a number with a space is found whole, exactly or by its start; each of its words only exactly" do
    queries = AccessionSearch.clause("TC 2011.0341.000.000").dig(:bool, :should)

    assert_includes queries, { term: { f: "accession_number_ssim", v: "TC 2011.0341.000.000" } }
    assert_includes queries, { prefix: { f: "accession_number_ssim", v: "TC 2011.0341.000.000" } }
    assert_includes queries, { term: { f: "accession_number_ssim", v: "TC" } }
    assert_includes queries, { term: { f: "accession_number_ssim", v: "2011.0341.000.000" } }
    assert_not_includes queries, { prefix: { f: "accession_number_ssim", v: "TC" } }, "TC alone would find every TC number"
    assert_equal 4, queries.size
  end

  test "the search rules keep a slash in an Accession number search, and only there" do
    assert_equal "2017/19/1/1", QueryRules.clean("2017/19/1/1", accession: true)
    assert_equal "2017 19 1 1", QueryRules.clean("2017/19/1/1")
    assert_equal "MG1/121", QueryRules.clean("MG1/121*", accession: true)
  end

  test "nothing that is not part of an accession number reaches Solr" do
    assert_equal %w[1982.0016], AccessionSearch.numbers(%(  "1982.0016*" ))
    assert_equal %w[ab], AccessionSearch.numbers("a:b")
    assert_empty AccessionSearch.numbers("*** ... --")
    assert_empty AccessionSearch.numbers("")
    assert_nil AccessionSearch.clause("   ")
  end

  test "a number is tried as typed and in capitals, exactly and as the start of a record's number" do
    clause = AccessionSearch.clause("mhm00033")
    queries = clause.dig(:bool, :should)

    assert_includes queries, { term: { f: "accession_number_ssim", v: "mhm00033" } }
    assert_includes queries, { term: { f: "accession_number_ssim", v: "MHM00033" } }
    assert_includes queries, { prefix: { f: "accession_number_ssim", v: "MHM00033" } }
    assert_equal 4, queries.size
  end

  test "one search looks for at most MAX_NUMBERS numbers, and at most MAX_NUMBERS single words" do
    assert_equal AccessionSearch::MAX_NUMBERS, AccessionSearch.numbers((1..50).map { |n| "N#{n}" }.join(", ")).size

    words = AccessionSearch.clause((1..50).map { |n| "w#{n}" }.join(" ")).dig(:bool, :should).count { |query| query[:term] } - 2
    assert_equal AccessionSearch::MAX_NUMBERS, words, "the whole number's two spellings, then at most MAX_NUMBERS words"
  end

  test "the search box's Accession number search finds the record with that number, and the other parts of its object" do
    needs_solr
    number = solr_value("accession_number_ssim:*.000.A*")
    stem = number[/\A\d+\.\d+/]

    found = search(q: stem, search_field: "accession")
    numbers = found.flat_map { |doc| Array(doc["accession_number_ssim"]) }

    assert found.any?, "a search for #{stem} finds records"
    assert numbers.all? { |value| value.start_with?(stem) }, "every record found has a number that begins with #{stem}"
    assert_includes numbers, number
  end

  private

  def solr_value(query)
    response = Blacklight.default_index.connection.get("select", params: { q: query, rows: 1, fl: "accession_number_ssim" })
    Array(response.dig("response", "docs", 0, "accession_number_ssim")).first.tap { |value| skip "no record matches #{query}" unless value }
  end

  def search(**params)
    builder = SearchBuilder.new(CatalogController.new).with(params)
    builder.rows = 50
    Blacklight.default_index.search(builder).documents
  end
end
