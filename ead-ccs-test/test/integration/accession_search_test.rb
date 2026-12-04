require "test_helper"

# CCS-561: 'Accession number' in the search box's field menu, in the Advanced search form, and at the bottom of each result card.
# AC#2 (a filter) was dropped in Jira: one value per record makes no filter. Against the Solr core at SOLR_URL.
class AccessionSearchIntegrationTest < ActionDispatch::IntegrationTest
  test "the search box's field menu offers Accession number after Description" do
    needs_solr
    get "/catalog", params: { q: "skull", any_assets: "1" }

    labels = css_select("select[name=search_field] option").map { |option| option.text.strip }
    assert_includes labels, "Accession number"
    assert_operator labels.index("Accession number"), :>, labels.index("Description")
  end

  test "an Accession number search finds the record, first, and each card shows its accession number at the bottom" do
    needs_solr
    number = any_accession_number
    get "/catalog", params: { q: number, search_field: "accession", any_assets: "1", view: "list" }

    assert_response :success
    first = css_select("article.result-card").first
    assert first, "the search finds a record"
    assert_equal "Accession number: #{number}", first.at_css(".result-card__accession").text.squish
    classes = first.at_css(".result-card__content").element_children.map { |child| child["class"].to_s }
    assert_operator classes.index("result-card__accession"), :>, classes.index("result-card__lines"), "the accession number comes after the card's lines"
  end

  test "an Accession number search from the browser is not narrowed to records with a digital asset, so the number is always found" do
    needs_solr
    number = any_accession_number
    get "/catalog", params: { q: number, search_field: "accession" } # no any_assets: as the search box sends it

    assert_response :success, "no redirect to add the default With a digital asset filter"
    assert_select ".result-card__accession-value", text: number
  end

  # Every kind of number in the index: with a slash, a space, an underscore, a comma, a colon, brackets, small letters
  test "a number is found first whatever characters it has, and none finds every number beginning with one of its short words" do
    needs_solr
    [ "accession_number_ssim:*\\/*", "accession_number_ssim:TC\\ *", "accession_number_ssim:*_*", "accession_number_ssim:*,*",
      "accession_number_ssim:*\\:*", "accession_number_ssim:*\\(*", "accession_number_ssim:/.*[a-z].*/" ].each do |query|
      number = accession_number_like(query)
      get "/catalog", params: { q: number, search_field: "accession", any_assets: "1", per_page: 100 }

      assert_response :success
      values = css_select(".result-card__accession-value").map(&:text)
      assert_equal number, values.first, "#{number} is found first"
      assert_operator values.size, :<, 20, "#{number} finds only that number and numbers that begin with it"
    end
  end

  test "the Advanced search form's Accession number rule finds a number with a slash" do
    needs_solr
    number = accession_number_like("accession_number_ssim:*\\/*")
    get "/catalog", params: { clause: { "0" => { field: "accession", query: number } }, any_assets: "1", search_field: "advanced" }

    assert_equal number, css_select(".result-card__accession-value").first&.text
  end

  test "several numbers typed with spaces between them each find their records, as before" do
    needs_solr
    first = accession_number_like("accession_number_ssim:MHM*")
    second = accession_number_like("accession_number_ssim:HFA*")
    get "/catalog", params: { q: "#{first} #{second}", search_field: "accession", any_assets: "1" }

    values = css_select(".result-card__accession-value").map(&:text)
    assert_includes values, first
    assert_includes values, second
  end

  test "lower case finds a number stored in capitals" do
    needs_solr
    number = accession_number_like("accession_number_ssim:/[A-Z]+[0-9]+/")
    get "/catalog", params: { q: number.downcase, search_field: "accession", any_assets: "1" }

    assert_select ".result-card__accession-value", text: number
  end

  test "words with nothing like an accession number in them find no records, and are never read as syntax" do
    needs_solr
    get "/catalog", params: { q: "*:* OR )(", search_field: "accession", any_assets: "1" }

    assert_response :success
    assert_select "article.result-card", count: 0
  end

  test "the Advanced search form has an Accession number row, and its rule finds by the start of the number" do
    needs_solr
    get "/catalog/advanced"
    assert_select "label", text: "Accession number"

    number = any_accession_number
    stem = number[/\A[^.]+\.[^.]+/] || number
    get "/catalog", params: { clause: { "0" => { field: "accession", query: stem } }, any_assets: "1", search_field: "advanced" }

    assert_response :success
    values = css_select(".result-card__accession-value").map(&:text)
    assert values.any?, "the rule finds records"
    assert values.all? { |value| value.start_with?(stem) }, "every record found has a number that begins with #{stem}: #{values.first(5)}"
  end

  private

  # A number with at least two dot-separated parts, so its first two are a start shared with nothing unrelated
  def any_accession_number = accession_number_like("accession_number_ssim:/[0-9]+[.][0-9]+[.].+/")

  def accession_number_like(query)
    response = Blacklight.default_index.connection.get("select", params: { q: query, rows: 1, fl: "accession_number_ssim", sort: "id asc" })
    Array(response.dig("response", "docs", 0, "accession_number_ssim")).first || skip("no record matches #{query}")
  end
end
