require "application_system_test_case"
require_relative "../support/stub_records"

# The record page's layout in every variant a record can be in, at a desktop and a phone width: axe (WCAG 2.2 AA rules too), no
# sideways scroll, one h1, the headings in order, nothing sticky, and targets at least 24px. The records are stand-ins (the Solr core
# holds no sensitive or withheld record, and no record of each kind by a known id), given to the record page through
# its controller's search service.
class RecordPageLayoutSystemTest < ApplicationSystemTestCase
  module RecordSolr
    mattr_accessor :documents

    def search_service
      return super unless RecordSolr.documents

      # The stand-in answers for its own records; any other id (a related record, the visitor's history) goes to the real index
      real = super
      Struct.new(:docs, :real) { def fetch(id, *rest) = docs.fetch(id) { real.fetch(id, *rest) } }.new(RecordSolr.documents, real)
    end
  end
  CatalogController.prepend(RecordSolr)

  LARGE = StubRecords::OPEN_LARGE
  THUMBS = StubRecords::OPEN_THUMBS

  BASE = { "title_tsim" => [ "Untitled [Timber eucalypt specimen cabinet]" ], "format" => [ "Object" ], "object_type_ssim" => [ "chest of drawers" ],
           "production_date_ssim" => [ "[c. 1919]" ], "creator_ssim" => [ "Grimwade, Sir Wilfrid Russell" ], "material_ssim" => [ "timber" ],
           "classification_ssim" => [ "furniture" ], "subject_ssim" => [ "Architecture, design and furniture" ],
           "collection_ssim" => [ "University Art Collection" ], "accession_number_ssim" => [ "1973.0755" ],
           "description_tsim" => [ "A cabinet of drawers. " * 30 ], "credit_line_tsim" => [ "The University of Melbourne Art Collection" ],
           "rights_ssim" => [ "[Copyright] Rights held by the University" ] }.freeze

  VARIANTS = {
    "imageless" => {},
    "one image, open" => { "licence_type_ssim" => [ "Public domain - Copyright expired" ], "digital_asset_large_paths_ssim" => LARGE.first(1), "digital_asset_paths_ssim" => THUMBS.first(1) },
    "several images, view-only" => { "licence_type_ssim" => [ "Copyright - Current" ], "digital_asset_large_paths_ssim" => LARGE, "digital_asset_paths_ssim" => THUMBS },
    "request-only" => { "licence_type_ssim" => [ "ICIP Rights" ], "digital_asset_large_paths_ssim" => LARGE, "digital_asset_paths_ssim" => THUMBS },
    "sensitive" => { "licence_type_ssim" => [ "Copyright - Current" ], "restrictions_tsi" => [ "Culturally sensitive images" ],
                     "digital_asset_large_paths_ssim" => LARGE, "digital_asset_paths_ssim" => THUMBS },
    # As the DAM sync writes them (Dam::SolrWriter): the index holds only the viewable assets' addresses, every asset's metadata
    "per-asset licences, one shown and one withheld" => {
      "digital_asset_metadata_ssm" => [ { "licence" => "CC BY", "format" => "image", "tier" => "open" }, { "licence" => "None", "format" => "image", "tier" => "request" } ].map(&:to_json),
      "digital_asset_large_paths_ssim" => LARGE.first(1), "digital_asset_paths_ssim" => THUMBS.first(1), "digital_asset_download_paths_ssim" => LARGE.first(1)
    },
    "DAM assets all withheld" => { "digital_asset_metadata_ssm" => [ { "licence" => "None", "format" => "image", "tier" => "request" } ].map(&:to_json) },
    "audio, video and PDF" => { "licence_type_ssim" => [ "Public domain - Copyright expired" ],
                                "digital_media_ssim" => [ "audio|audio/mpeg|/digital-assets/media/GraingerLowRes.mp3|Interview", "video|video/mp4|/digital-assets/media/v.mp4|Film", "pdf|application/pdf|/d.pdf|Report" ] }
  }.freeze

  WIDTHS = { "desktop" => [ 1440, 900 ], "phone" => [ 390, 844 ] }.freeze
  SIZES = WIDTHS.merge("narrow" => [ 320, 800 ]).freeze

  teardown do
    RecordSolr.documents = nil
    page.current_window.resize_to(1440, 900)
  end

  def document(extra) = SolrDocument.new(BASE.merge("id" => "emu-9044").merge(extra)).tap { |doc| doc.instance_variable_set(:@response, Blacklight::Solr::Response.new({ "response" => { "docs" => [] } }, {})) }

  def open_record(extra, width)
    RecordSolr.documents = { "emu-9044" => document(extra) }
    page.current_window.resize_to(*SIZES.fetch(width))
    visit "/catalog/emu-9044"
    assert_selector "h1"
    assert_no_selector "html[aria-busy]"
  end

  VARIANTS.each do |name, extra|
    WIDTHS.each_key do |width|
      test "a #{name} record at #{width} width has no axe violations, one h1, ordered headings, no sideways scroll and nothing sticky" do
        open_record(extra, width)

        assert_accessible(tags: AXE_TAGS + WCAG22_TAGS, except: [ "region" ])
        assert_selector "h1", count: 1
        assert_selector ".record-page section.record-summary header.record-header h1"
        assert_equal false, page.evaluate_script("document.documentElement.scrollWidth > document.documentElement.clientWidth")

        outline = page.evaluate_script("[...document.querySelectorAll('#main-container h1, #main-container h2, #main-container h3')].filter(e => e.getClientRects().length > 0).map(e => e.tagName + ' ' + e.textContent.trim())")
        # the media band comes first in this layout, so its (visually hidden) "Digital assets" h2 may precede the title
        before_title = outline.take_while { |heading| !heading.start_with?("H1") }
        assert before_title.all? { |heading| heading.match?(/\AH2 Digital assets?\z/) }, outline.inspect
        levels = outline.drop(before_title.size).map { |heading| heading[1].to_i }
        assert levels.each_cons(2).all? { |a, b| b <= a + 1 }, "headings skip a level: #{outline.inspect}"
        assert_includes outline, "H2 Object details"
        assert_includes outline, "H2 Copyright and use"

        sticky = page.evaluate_script("[...document.querySelectorAll('#main-container *')].filter(e => e.getClientRects().length > 0 && ['sticky', 'fixed'].includes(getComputedStyle(e).position)).map(e => e.tagName + '.' + e.className)")
        assert_empty sticky

        small = page.evaluate_script(<<~JS)
          [...document.querySelectorAll('.record-actions button, .record-actions a, .digital-assets__toolbar button, .digital-assets__toolbar a')]
            .filter(e => e.getClientRects().length > 0).map(e => e.getBoundingClientRect()).filter(r => r.height < 24 || r.width < 24).length
        JS
        assert_equal 0, small, "a control is smaller than 24px"
      end
    end
  end

  test "at 320px every variant fits without scrolling sideways, long Collection ID and all" do
    VARIANTS.each_value do |extra|
      open_record(extra.merge("title_tsim" => [ "A very long title with Supercalifragilisticexpialidocious-and-more words" ]), "narrow")
      assert_equal false, page.evaluate_script("document.documentElement.scrollWidth > document.documentElement.clientWidth")
    end
  end

  test "an imageless record starts at its header: the plain sentence, no media box, and a request link where the collection takes questions" do
    open_record({}, "desktop")

    assert_selector ".no-image", text: "No image of this record is available online."
    assert_no_selector ".digital-assets"
    assert_selector ".no-image a[target=_blank]"
    assert_equal "H1", page.evaluate_script("document.querySelector('#main-container h1, #main-container header h1').tagName")
  end

  test "the media sits on the page, whole, with no dark band and no minimum height; dark only in full screen" do
    open_record(VARIANTS.fetch("one image, open"), "desktop")

    background = page.evaluate_script("getComputedStyle(document.querySelector('.digital-assets')).backgroundColor")
    assert_equal "rgba(0, 0, 0, 0)", background
    assert_equal "0px", page.evaluate_script("getComputedStyle(document.querySelector('.digital-assets__stage')).minHeight")
    image = page.evaluate_script("(() => { const i = document.querySelector('.digital-assets__image'); return [i.clientHeight, window.innerHeight, getComputedStyle(i).objectFit] })()")
    assert_operator image[0], :<=, image[1] * 0.71
    assert_equal "contain", image[2]
  end

  test "an open record's toolbar has the access chip, the licence and labelled buttons, and no download; nor has a view-only record" do
    open_record(VARIANTS.fetch("one image, open"), "desktop")
    assert_selector ".digital-assets__toolbar .digital-assets__access", text: "Open: view and reuse"
    assert_no_selector "a[download], .digital-assets a[href*='/digital-assets/']"
    assert_selector ".digital-assets__toolbar button", text: "Media information"

    open_record(VARIANTS.fetch("several images, view-only"), "desktop")
    assert_selector ".record-actions .access-notice--view-only"
    assert_no_selector "a[download]"
    assert_no_selector ".digital-assets a[href*='/digital-assets/']"
  end

  WIDTHS.each_key do |width|
    test "a record with one licensed and one unlicensed image at #{width} width shows the licensed one and says the other is withheld" do
      open_record(VARIANTS.fetch("per-asset licences, one shown and one withheld"), width)

      assert_selector ".digital-assets__main img[src^='#{LARGE.first}']"
      # a tooltip: closed, only its button shows; opened, its popover holds the notice and the request link; Escape closes it
      assert_no_selector ".access-notice--partly-withheld"
      find(".digital-assets .access-tip__button", text: "1 more digital asset is not shown").click
      assert_selector ".access-tip__button[aria-expanded=true]"
      assert_selector ".digital-assets .access-notice--partly-withheld", text: "1 other digital asset of this record is not shown here"
      assert_selector ".access-notice--partly-withheld a[href='/access-requests/new?document_id=emu-9044']", text: "Request access to it"
      notice = page.evaluate_script("(() => { const r = document.querySelector('.access-notice--partly-withheld').getBoundingClientRect(); return [r.left >= 0, r.right <= window.innerWidth] })()")
      assert_equal [ true, true ], notice, "the tooltip fits the width"
      assert_accessible(tags: AXE_TAGS + WCAG22_TAGS, within: ".access-tip")
      find(".access-tip__button").send_keys(:escape)
      assert_no_selector ".access-notice--partly-withheld"
      assert_no_selector "a[download]"
      assert_selector ".digital-assets__licence", text: "CC BY"
    end
  end

  # The colour behind an element: the first ancestor (or itself) with a background that is not transparent
  BACKGROUND_JS = "(el) => { for (let n = el; n; n = n.parentElement) { const c = getComputedStyle(n).backgroundColor; if (c !== 'rgba(0, 0, 0, 0)' && c !== 'transparent') return c } return 'rgb(255, 255, 255)' }".freeze

  def contrast(foreground, background)
    light = ->(css) do
      channels = css.scan(/\d+(?:\.\d+)?/).first(3).map { |value| value.to_f / 255 }.map { |c| c <= 0.03928 ? c / 12.92 : ((c + 0.055) / 1.055)**2.4 }
      (0.2126 * channels[0]) + (0.7152 * channels[1]) + (0.0722 * channels[2])
    end
    lighter, darker = [ light.call(foreground), light.call(background) ].minmax.reverse
    (lighter + 0.05) / (darker + 0.05)
  end

  def measure(selector, script)
    page.evaluate_script("(() => { const background = #{BACKGROUND_JS}; const el = document.querySelector(#{selector.to_json}); #{script} })()")
  end

  SIZES.each_key do |size|
    test "the partly-withheld tooltip meets WCAG 2.2 AA at #{size} width: name and state, keyboard, focus, contrast, size, reflow" do
      open_record(VARIANTS.fetch("per-asset licences, one shown and one withheld"), size == "desktop" ? "desktop" : "phone")
      page.current_window.resize_to(*SIZES.fetch(size))
      button = ".access-tip__button"

      # 4.1.2: a real button, named by its text, its state and the popover it controls
      assert_selector "button#{button}[type=button][aria-expanded=false][aria-controls=access-tip-withheld]", text: "1 more digital asset is not shown"
      assert_selector "#access-tip-withheld[hidden]", visible: :all
      # 2.5.8: at least 24 by 24 CSS pixels
      width, height = measure(button, "const r = el.getBoundingClientRect(); return [r.width, r.height]")
      assert_operator height, :>=, 24
      assert_operator width, :>=, 24
      # 1.4.3: the button's text against what is behind it
      fg, bg = measure(button, "return [getComputedStyle(el).color, background(el)]")
      assert_operator contrast(fg, bg), :>=, 4.5, "button text #{fg} on #{bg}"

      # 2.1.1, 2.4.7, 1.4.11: opened from the keyboard; the focus ring is visible and stands out from what is behind it
      find(button).execute_script("this.focus()")
      page.driver.browser.keyboard.type(:Enter)
      assert_selector "#{button}[aria-expanded=true]"
      ring, ring_width, behind = measure(button, "const s = getComputedStyle(el); return [s.outlineColor, parseFloat(s.outlineWidth), background(el.parentElement)]")
      assert_operator ring_width, :>=, 2
      assert_operator contrast(ring, behind), :>=, 3, "focus ring #{ring} on #{behind}"

      # 1.4.3: the popover's text and link, once it has faded in
      wait_for_animations
      text, panel = measure(".access-tip__popover .access-notice__body", "return [getComputedStyle(el).color, background(el)]")
      assert_operator contrast(text, panel), :>=, 4.5
      link, = measure(".access-tip__popover .access-notice__action a", "return [getComputedStyle(el).color]")
      assert_operator contrast(link, panel), :>=, 4.5
      # 1.4.10: the popover fits the window, with no sideways scroll
      fits = measure(".access-tip__popover", "const r = el.getBoundingClientRect(); return r.left >= 0 && r.right <= window.innerWidth")
      assert fits, "the popover fits the window at #{size}"
      assert page.evaluate_script("document.documentElement.scrollWidth <= window.innerWidth"), "no sideways scroll at #{size}"

      # 2.4.11: Tab moves into the popover's link, which nothing covers
      page.driver.browser.keyboard.type(:Tab)
      assert page.evaluate_script("document.activeElement.matches('.access-tip__popover a')"), "Tab goes to the request link"
      uncovered = measure(".access-tip__popover a", "el.scrollIntoView({ block: 'center' }); const r = el.getBoundingClientRect(); const hit = document.elementFromPoint(r.left + r.width / 2, r.top + r.height / 2); return el === hit || el.contains(hit)")
      assert uncovered, "the focused link is not obscured"
      wait_for_animations # the popover fades in over 150ms: axe reads its colours once it is whole
      assert_accessible(tags: AXE_TAGS + WCAG22_TAGS, within: ".access-tip")

      # Escape closes it and puts focus back on the button (2.1.2: no keyboard trap); a click elsewhere closes it too
      page.driver.browser.keyboard.type(:Escape)
      assert_selector "#{button}[aria-expanded=false]"
      assert page.evaluate_script("document.activeElement.matches('.access-tip__button')"), "focus is back on the button"
      find(button).click
      assert_selector "#{button}[aria-expanded=true]"
      find("h1", match: :first).click
      assert_selector "#{button}[aria-expanded=false]"
    end
  end

  WIDTHS.each_key do |width|
    test "several images at #{width} width: every one is a thumbnail, the one on show is pressed, choosing another shows it and moves the press" do
      open_record(VARIANTS.fetch("several images, view-only"), width)

      thumbs = all(".digital-assets__others button.digital-assets__other")
      assert_equal LARGE.size, thumbs.size, "every image, the first among them"
      assert_equal [ "true" ] + [ "false" ] * (LARGE.size - 1), thumbs.map { |b| b["aria-pressed"] }
      assert_selector ".digital-assets__main img.digital-assets__image.is-revealed[src^='#{LARGE.first}']"

      thumbs.last.click
      assert_selector ".digital-assets__main img.digital-assets__image.is-revealed[src^='#{LARGE.last}']"
      assert_selector ".digital-assets__main img.digital-assets__image:not(.is-failed)"
      assert_match(/image #{LARGE.size} of #{LARGE.size}/, find(".digital-assets__image")["alt"])
      assert_equal [ "false" ] * (LARGE.size - 1) + [ "true" ], all(".digital-assets__other").map { |b| b["aria-pressed"] }
      # the chosen one has its frame; keyboard focus has its own ring
      frame = page.evaluate_script("getComputedStyle(document.querySelector('.digital-assets__other[aria-pressed=true]')).borderTopColor")
      assert_equal "rgb(71, 200, 240)", frame
      all(".digital-assets__other").first.execute_script("this.focus()")
      page.driver.browser.keyboard.type(:Enter) # Enter on a focused thumbnail chooses it
      assert_equal "true", all(".digital-assets__other").first["aria-pressed"]
      assert_selector ".digital-assets__image[src^='#{LARGE.first}']"
      assert_accessible(tags: AXE_TAGS + WCAG22_TAGS, within: ".digital-assets")
    end
  end

  test "a record whose DAM assets are all withheld has the request notice and no image" do
    open_record(VARIANTS.fetch("DAM assets all withheld"), "desktop")

    assert_selector ".digital-assets .access-notice--request", text: "This record is available on request"
    assert_no_selector ".digital-assets img, .access-notice--partly-withheld"
  end

  test "a request-only or sensitive record has no asset address in its page" do
    %w[request-only sensitive].each do |name|
      open_record(VARIANTS.fetch(name), "desktop")
      assert_no_selector ".record-page img[src*='/digital-assets/']"
      layout = page.evaluate_script("document.querySelector('.record-page').outerHTML")
      assert_not_includes layout, "/digital-assets/"
    end
  end

  test "the media band spans the page; from 1024px the details and the Copyright card are two columns, below it one column in the same order" do
    open_record(VARIANTS.fetch("one image, open"), "desktop")
    band, details, side = %w[.record-band .record-main__details .record-main__side].map { |selector| page.evaluate_script("document.querySelector('#{selector}').getBoundingClientRect().toJSON()") }
    assert_operator details["top"], :>=, band["bottom"]
    assert_operator side["left"], :>=, details["right"]

    open_record(VARIANTS.fetch("one image, open"), "phone")
    # one column: summary, actions, details, then the Copyright card
    details, copyright = %w[.record-main__details .record-copyright].map { |selector| page.evaluate_script("document.querySelector('#{selector}').getBoundingClientRect().toJSON()") }
    assert_operator copyright["top"], :>=, details["bottom"]
  end

  # The side column (Dean, 4 Dec 2026): the record's tools in one card, then two cards with one job each, in one frame and one title
  # style: Copyright and use (rights only) and Contact the collection team (its own card, with the column's one filled button).
  # Related records are a full-width section under both columns (#141), not part of it.
  SIDE_CARDS = %w[.record-actions__row .record-copyright .record-contact].freeze

  test "the side column: the record's tools in one card, then Copyright and use and Contact the collection team, matching cards" do
    open_record(VARIANTS.fetch("one image, open"), "desktop")

    parts = page.evaluate_script("[...document.querySelector('.record-main__side').children].map(c => ['record-summary__actions', 'record-copyright', 'record-contact'].find(n => c.classList.contains(n)) || c.className)")
    assert_equal %w[record-summary__actions record-copyright record-contact], parts
    assert_selector "section.record-contact[aria-labelledby=contact-collection-heading] h2#contact-collection-heading", text: "Contact the collection team"
    assert_no_selector "aside.record-copyright .contact-collection"
    assert_selector "aside.record-copyright a.arrow-link.arrow-link--icon[href='/help#copyright']", text: "About copyright and terms of use"

    frames = page.evaluate_script("#{SIDE_CARDS.to_json}.map(s => { const e = document.querySelector('.record-main__side ' + s), c = getComputedStyle(e); return [Math.round(e.getBoundingClientRect().width), c.borderTopWidth, c.borderTopColor] })")
    # (the tools card's own background is the border colour: it shows through the 1px gaps as the rules between its white cells)
    assert_equal 1, frames.uniq.size, "every side card the column's width, with one border: #{frames}"
    titles = page.evaluate_script("['.record-copyright__title', '.record-contact .contact-collection__heading'].map(s => { const c = getComputedStyle(document.querySelector(s)); return [c.fontFamily, c.fontSize, c.fontWeight, c.color] })")
    assert_equal 1, titles.uniq.size, "every side card title in one style: #{titles}"
    assert_operator titles.first[1].to_f, :<, page.evaluate_script("parseFloat(getComputedStyle(document.querySelector('.record-details__title')).fontSize)"), "side titles are smaller than Object details"

    tools = page.evaluate_script("[...document.querySelectorAll('.record-actions__row :is(.toggle-bookmark-label, .list-menu__button:not([hidden]), .cite__button, .share__button)')].map(b => { const r = b.getBoundingClientRect(), card = document.querySelector('.record-actions__row').getBoundingClientRect(); return [Math.round(r.height), r.left >= card.left - 1 && r.right <= card.right + 1 && r.top >= card.top - 1 && r.bottom <= card.bottom + 1, getComputedStyle(b).borderTopWidth] })")
    assert_equal 4, tools.size
    assert tools.all? { |height, inside, _| height >= 44 && inside }, "each tool at least 44px tall, inside the one card: #{tools}"
    assert tools.all? { |_, _, border| border == "0px" }, "the tools are cells of one card, not four boxes: #{tools}"

    filled = page.evaluate_script("[...document.querySelectorAll('.record-main__side a, .record-main__side button')].filter(e => e.getClientRects().length && !['rgba(0, 0, 0, 0)', 'rgb(255, 255, 255)'].includes(getComputedStyle(e).backgroundColor)).map(e => e.textContent.replace(/\\s+/g, ' ').trim())")
    assert_equal [ "Contact us about this record" ], filled, "Contact us is the column's one filled button"
    button, content = page.evaluate_script("[document.querySelector('.contact-collection__button').getBoundingClientRect().width, document.querySelector('.record-contact').clientWidth]")
    assert_operator button, :>=, content - 2 * 24 - 1, "Contact us spans its card"
  end

  test "on a phone the side column's cards follow the details, in the same order, with no sideways scroll" do
    open_record(VARIANTS.fetch("one image, open"), "phone")

    boxes = page.evaluate_script("['.record-main__details', '.record-copyright', '.record-contact'].map(s => { const r = document.querySelector(s).getBoundingClientRect(); return [Math.round(r.top), Math.round(r.bottom)] })")
    boxes.each_cons(2) { |above, below| assert_operator below[0], :>=, above[1], "#{boxes}" }
    assert_equal false, page.evaluate_script("document.documentElement.scrollWidth > document.documentElement.clientWidth")
    assert_accessible(tags: AXE_TAGS + WCAG22_TAGS, except: [ "region" ])
  end

  test "the Copyright card is always open and states the record's rights, on a phone and a desktop" do
    %w[phone desktop].each do |width|
      open_record({}, width)
      assert_no_selector "details.record-accordion"
      assert_selector "aside.record-copyright h2", text: "Copyright and use"
      assert_selector "aside.record-copyright", text: "Rights held by the University"
      assert_selector "aside.record-copyright a[href='/help#copyright']", text: "About copyright and terms of use"
    end
  end

  test "the Tab key moves through the record page in the order it reads, and each stop shows a focus ring" do
    open_record(VARIANTS.fetch("one image, open"), "desktop")
    # start on the last control before the media band (the band comes first in this layout, then the title and the actions)
    page.evaluate_script(<<~JS)
      (() => { const all = [...document.querySelectorAll('a[href], button, input, select, summary, [tabindex]:not([tabindex="-1"])')].filter(e => e.getClientRects().length > 0 && !e.disabled),
                     first = all.findIndex(e => e.closest('.record-band')); all[first - 1].focus() })()
    JS

    stops = 16.times.map do
      page.driver.browser.keyboard.type(:Tab)
      page.evaluate_script(<<~JS)
        (() => { const e = document.activeElement, t = e.type === 'checkbox' ? e.closest('label') : e, s = getComputedStyle(t); return { text: (e.textContent || e.value || '').trim().replace(/\\s+/g, ' ').slice(0, 30), ring: s.outlineStyle !== 'none' && parseFloat(s.outlineWidth) >= 2 } })()
      JS
    end
    texts = stops.map { |stop| stop["text"] }

    assert stops.all? { |stop| stop["ring"] }, stops.reject { |stop| stop["ring"] }.inspect
    # the media band's buttons and toolbar, then the header (Copy), in that order
    order = [ "Media information", "Full screen", "Copy" ].map { |label| texts.index { |text| text.include?(label) } }
    assert_equal order.compact.sort, order.compact, texts.inspect
    assert_operator order.compact.size, :>=, 2, texts.inspect
  end
end
