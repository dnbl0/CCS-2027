require "application_system_test_case"

# The main journeys through a real browser, against the Solr core at SOLR_URL (see application_system_test_case.rb)
class SearchJourneysTest < ApplicationSystemTestCase
  setup do
    # The Acknowledgement of Country dialog would sit over the home page; it is covered by its own test
    page.driver.set_cookie("country_acknowledged", "1")
  end

  test "searching from the home page lists the matching records as a mosaic" do
    visit root_path
    within(".ccs-hero__search") do
      fill_in "q", with: "skull"
      click_button "Search"
    end

    assert_current_path(%r{\A/catalog\?.*q=skull})
    assert_current_path(/has_digital_asset/) # on by default (SearchDefaults)
    # Off: the switch beside sort where the search finds records with a digital asset; the pill on an empty page, which has no toolbar
    if page.has_selector?("#digital-asset-switch", wait: 1)
      find("#digital-asset-switch[aria-checked=true]").click
    else
      find(".no-results__filters .filter-has_digital_asset a.remove").click
    end
    assert_current_path(/any_assets=1/)
    assert_selector "#digital-asset-switch[aria-checked=false]"
    assert_selector ".result-card", minimum: 12
    assert_selector ".documents-masonry"
  end

  test "a search with no matches at all: the light search band, no sidebar, and what to try" do
    visit search_catalog_path(any_assets: "1", q: "zzzqxqxnomatch")

    assert_selector ".search-banner--no-results"
    assert_no_selector ".search-banner__title"
    assert_no_selector "#sidebar"
    assert_no_selector "#sortAndPerPage"
    assert_selector ".no-results__title", exact_text: I18n.t("blacklight.search.zero_results.title")
    assert_text "Try different or broader search terms."
    assert_selector ".no-results__list li", count: 3
    assert_no_selector ".no-results__filters"
    # the search is a removable tag in the band's field (SearchTermTagsComponent), the field left for words to add
    assert_selector ".search-banner--no-results .search-terms__tag", text: /\Azzzqxqxnomatch\z/i
    assert_equal "", find(".search-banner--no-results #q").value
  end

  test "a home page search that finds nothing shows the default filter as a pill, and taking it off keeps the search" do
    visit root_path
    within(".ccs-hero__search") do
      fill_in "q", with: "zzzqxqxnomatch"
      click_button "Search"
    end

    assert_selector ".no-results__filters", text: /filters/i
    assert_text "Try removing a filter or broadening your search terms."
    assert_no_text(/\d+ results?/)

    within(".no-results__filters") { find(".filter-has_digital_asset a.remove").click }
    assert_no_selector ".no-results__filters"
    assert_text "Try different or broader search terms."
    assert_current_path(/q=zzzqxqxnomatch/)
    assert_current_path(/any_assets=1/)
    assert_selector ".search-banner .search-terms__tag", text: /\Azzzqxqxnomatch\z/i
  end

  test "a search that finds nothing makes one Solr request, no more" do
    searches = 0
    original = Blacklight::Solr::Repository.instance_method(:search)
    Blacklight::Solr::Repository.define_method(:search) do |*args, **kwargs|
      searches += 1
      original.bind_call(self, *args, **kwargs)
    end

    visit search_catalog_path(q: "zzzqxqxnomatch", f: { has_digital_asset: [ "with" ] })
    assert_selector ".no-results__filters"
    assert_equal 1, searches
  ensure
    Blacklight::Solr::Repository.define_method(:search, original)
  end

  test "the view buttons switch between the mosaic and the list" do
    visit search_catalog_path(any_assets: "1", q: "skull")
    assert_selector ".documents-masonry"

    find("a.view-type-list").click
    assert_no_selector ".documents-masonry"
    assert_selector ".documents-list .result-card, .result-card", minimum: 1
    assert_current_path(%r{view=list})
  end

  test "choosing a filter narrows the results and shows what was chosen" do
    visit search_catalog_path(any_assets: "1", q: "skull")
    everything = find(".search-banner__desc").text

    visit search_catalog_path(any_assets: "1", q: "skull", f: { collection_ssim: [ "Medical History Museum" ] })

    assert_selector ".result-card", minimum: 1
    assert_text "Medical History Museum"
    assert_not_equal everything, find(".search-banner__desc").text, "the result count changes"
  end

  test "opening a result shows the record and its breadcrumb leads back to the results" do
    visit search_catalog_path(any_assets: "1", q: "skull")
    title = first(".result-card .document-title-heading a").text
    first(".result-card .document-title-heading a").click

    assert_current_path(%r{\A/catalog/.+})
    assert_selector "h1", text: title.split.first
    assert_selector "nav.page-breadcrumbs li > span[aria-current=page]"

    click_link "Search results"
    assert_current_path(%r{\A/catalog\?})
    assert_selector ".result-card", minimum: 1
  end

  test "result card media takes the image's own shape: nothing is cropped or letterboxed, in the mosaic and the list" do
    %w[mosaic list].each do |view|
      visit search_catalog_path(q: "harp", view: view)
      assert_selector ".result-card__media img", minimum: 1

      # The DAM's thumbnails come from its own host, so give the first ones a moment to load
      page.document.synchronize(5) { raise Capybara::ElementNotFound, "no thumbnail loaded" unless page.evaluate_script('Array.from(document.querySelectorAll(".result-card__media img")).some((img) => img.complete && img.naturalWidth > 0)') }
      shapes = page.evaluate_script(<<~JS)
        Array.from(document.querySelectorAll(".result-card__media img"))
          .filter((img) => img.complete && img.naturalWidth > 0)
          .map((img) => {
            const box = img.parentElement.getBoundingClientRect();
            const shown = img.getBoundingClientRect();
            return {
              src: img.currentSrc,
              ratioGap: Math.abs(shown.width / shown.height - img.naturalWidth / img.naturalHeight),
              boxGap: Math.abs(box.height - shown.height)
            };
          })
      JS
      assert_not_empty shapes, "#{view} view shows no loaded thumbnails"
      shapes.each do |shape|
        assert_operator shape["ratioGap"], :<, 0.02, "#{view} view distorts or crops #{shape['src']}"
        assert_operator shape["boxGap"], :<, 1.5, "#{view} view letterboxes #{shape['src']}"
      end
    end
  end

  test "the advanced search link is a standalone page, Blacklight's own form, not a modal" do
    visit search_catalog_path(any_assets: "1", q: "skull")
    click_link "Advanced search"

    assert_current_path(%r{\A/catalog/advanced\?.*clause.*skull})
    assert_no_selector "dialog#blacklight-modal[open]"
    assert_selector "h1", text: "Advanced search"
    assert_selector "nav.page-breadcrumbs li", text: "Advanced search"
    assert_selector "form.advanced"
  end

  test "the advanced search form is Blacklight's own: one fixed row per search field, a plain match-all/any select" do
    visit search_catalog_path(any_assets: "1", q: "skull")
    click_link "Advanced search"

    op = find("select#op", visible: :all)
    assert_equal %w[must should], op.all("option", visible: :all).map { |o| o["value"] }

    fill_in "Title", with: "portrait"
    find("form.advanced").evaluate_script("this.requestSubmit()")
    assert_current_path(%r{clause%5B\d%5D%5Bfield%5D=title|clause\[\d\]\[field\]=title})
  end

  test "the pagination is centred under the results" do
    visit search_catalog_path(any_assets: "1", q: "skull")
    assert_selector ".paginate-section .pagination"

    offsets = page.evaluate_script(<<~JS)
      (function () {
        var list = document.querySelector(".paginate-section .pagination").getBoundingClientRect();
        var items = document.querySelectorAll(".paginate-section .pagination > li");
        var first = items[0].getBoundingClientRect(), last = items[items.length - 1].getBoundingClientRect();
        return { left: first.left - list.left, right: list.right - last.right };
      })()
    JS
    assert_in_delta offsets["left"], offsets["right"], 2, "the page links sit in the middle of the row"
    assert_operator offsets["left"], :>, 50
  end

  test "the back to top button appears once scrolled and returns to the top" do
    visit search_catalog_path(any_assets: "1", q: "skull")
    assert_no_selector "button.back-to-top", visible: true

    page.execute_script("window.scrollTo(0, 1500)")
    assert_selector "button.back-to-top.is-visible[aria-label='Back to top']", visible: true
    assert_equal "fixed", page.evaluate_script("getComputedStyle(document.querySelector('.back-to-top')).position")

    find("button.back-to-top").click
    using_wait_time(5) { assert_equal 0, page.evaluate_script("Math.round(window.scrollY)") }
    assert_no_selector "button.back-to-top", visible: true
  end

  test "the results page and its banner have no maximum width: the sidebar touches the left edge and the footer keeps the page container" do
    # [window width, banner title left edge (32px gutter, 16px on a phone), footer left edge (1200px of content centred)]
    [ [ 1440, 32, 120 ], [ 2000, 32, 400 ], [ 1000, 32, 32 ], [ 390, 16, 16 ] ].each do |width, banner_left, footer_left|
      page.driver.resize(width, 900)
      visit search_catalog_path(any_assets: "1", q: "skull")
      assert_selector ".result-card", minimum: 1

      edges = page.evaluate_script(<<~JS)
        (() => {
          const l = (sel) => Math.round(document.querySelector(sel).getBoundingClientRect().left);
          const rightGap = (sel) => Math.round(innerWidth - document.querySelector(sel).getBoundingClientRect().right);
          return { title: l(".search-banner__title"), footer: l(".site-footer__acknowledgement h2"),
                   main: Math.round(document.querySelector("#main-container").getBoundingClientRect().width),
                   sidebar: document.querySelector("#sidebar") && innerWidth >= 992 ? l("#sidebar") : null,
                   results: innerWidth >= 992 ? rightGap("#content") + parseInt(getComputedStyle(document.querySelector("#content")).paddingRight) : null, overflow: document.documentElement.scrollWidth - innerWidth };
        })()
      JS

      assert_equal banner_left, edges["title"], "banner title at #{width}px"
      assert_equal footer_left, edges["footer"], "footer at #{width}px"
      assert_equal width, edges["main"], "the results fill the window at #{width}px"
      assert_equal 0, edges["sidebar"], "sidebar at #{width}px" if width >= 992
      assert_equal 32, edges["results"], "the results end 32px from the right edge at #{width}px" if width >= 992
      assert_equal 0, edges["overflow"], "no horizontal scroll at #{width}px"
    end
  end

  test "with reduced motion the back to top button returns to the top at once" do
    page.driver.resize(1000, 900)
    page.driver.browser.page.command("Emulation.setEmulatedMedia", features: [ { name: "prefers-reduced-motion", value: "reduce" } ])
    visit search_catalog_path(any_assets: "1", q: "skull")
    page.execute_script("window.scrollTo(0, 1500)")
    assert_selector "button.back-to-top.is-visible", visible: true

    assert_equal "auto", page.evaluate_script("getComputedStyle(document.documentElement).scrollBehavior")
    assert_equal "0s", page.evaluate_script("getComputedStyle(document.querySelector('.back-to-top')).transitionDuration")
    # click and read the position in the same task: a smooth scroll would not have moved yet
    assert_equal 0, page.evaluate_script("(() => { document.querySelector('.back-to-top').click(); return Math.round(window.scrollY) })()")
  end

  test "on a phone the menu opens and its Help section shows the help pages" do
    page.driver.resize(390, 800)
    visit root_path

    assert_no_selector "#site-nav", visible: true
    find("button.site-header__menu").click
    assert_selector "#site-nav", visible: true

    find("button.site-nav__trigger[aria-controls=site-nav-help]").click
    assert_selector "#site-nav-help a", text: "Frequently asked questions", visible: true
  end
end
