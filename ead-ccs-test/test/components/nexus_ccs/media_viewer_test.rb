require "test_helper"
require "view_component/test_helpers"
require "capybara/minitest"

# The record page's media markup, per access tier: no image address in the page for a record whose images are not being shown.
# The zoom viewer (CCS-57) was removed from the record page at Dean's request on 3 Dec 2026; Compare (CCS-58) is in the actions column.
class MediaViewerComponentTest < ActiveSupport::TestCase
  include ViewComponent::TestHelpers
  include Capybara::Minitest::Assertions

  Presenter = Struct.new(:document)

  def page = Capybara::Node::Simple.new(rendered_content)

  def render_for(fields)
    fields = { "id" => "emu-1", "title_tsim" => [ "A portrait" ], "licence_type_ssim" => [ "Public domain - Copyright expired" ],
               "digital_asset_paths_ssim" => [ "/digital-assets/thumbs/a.jpg", "/digital-assets/thumbs/b.jpg" ],
               "digital_asset_large_paths_ssim" => [ "/digital-assets/large/a.jpg", "/digital-assets/large/b.jpg" ] }.merge(fields)
    render_inline(NexusCcs::DigitalAssetsComponent.new(presenter: Presenter.new(SolrDocument.new(fields))))
  end

  test "an open record shows its image with no zoom viewer (no Zoom and pan, no IIIF viewer)" do
    render_for({ MediaTypes::IIIF_INFO_FIELD => [ "https://iiif.example.org/a/info.json", "" ] })

    assert_selector "img.digital-assets__image[src='/digital-assets/large/a.jpg']"
    assert_no_selector ".deep-zoom, [data-controller=deep-zoom]", visible: :all
    assert_no_text "Zoom and pan"
    assert_not_includes rendered_content, "info.json"
    assert_no_selector ".compare-actions" # Compare is in the actions column (RecordActionsComponent)
  end

  test "a withheld record offers neither, and has no image address in the page" do
    render_for("licence_type_ssim" => [ "ICIP Rights" ])

    assert_no_selector ".deep-zoom", visible: :all
    assert_no_selector ".compare-actions", visible: :all
    assert_not_includes rendered_content, "/digital-assets/"
  end

  test "a view-only record shows its image, and no link to the file" do
    render_for("licence_type_ssim" => [ "Copyright - Current" ])

    assert_selector "img.digital-assets__image"
    assert_no_selector "a[href='/digital-assets/large/b.jpg']"
  end

  test "a sensitive record has none of it until the visitor has chosen to view it" do
    render_for("restrictions_tsi" => [ "Culturally sensitive images" ])

    assert_no_selector ".deep-zoom", visible: :all
    assert_no_selector ".compare-actions", visible: :all
    assert_not_includes rendered_content, "/digital-assets/"
  end

  test "a file with no viewer says it cannot be previewed, and never offers the file (the site offers no downloads)" do
    media = { "digital_media_ssim" => [ "model|model/gltf-binary|/m/skull.glb|Skull scan" ] }
    render_for(media)
    assert_selector ".digital-assets__unsupported", text: /3d model cannot be previewed here/i
    assert_no_selector "a[href='/m/skull.glb']"

    render_for(media.merge("licence_type_ssim" => [ "Copyright - Current" ]))
    assert_no_selector "a[href='/m/skull.glb']"
  end

  test "captions and a transcript are offered when the record has them" do
    render_for("digital_media_ssim" => [ "video|video/mp4|/v.mp4|Film|/v.vtt|/v.html" ])

    assert_selector "video track[kind=captions][src='/v.vtt'][srclang=en]", visible: :all
    assert_selector ".digital-assets__transcript a[href='/v.html'][target=_blank]", text: /Transcript of Film/
  end

  DAM_LARGE = "https://unimelbourne.widen.net/content/abc123/jpeg/portrait.jpg?w=2000".freeze

  test "a DAM image is shown at its own address" do
    render_for("digital_asset_large_paths_ssim" => [ DAM_LARGE ], "digital_asset_paths_ssim" => [ DAM_LARGE ])

    assert_selector "img.digital-assets__image[src='#{DAM_LARGE}']"
  end

  test "DAM audio and video play inline from their own address; a type the browser cannot use is left for it to work out" do
    render_for("digital_media_ssim" => [ "audio|audio/mpeg|https://unimelbourne.widen.net/content/a1/original/song.mp3|song.mp3",
                                         "video|application/octet-stream|https://unimelbourne.widen.net/content/v1/original/film|film" ])

    assert_selector "audio[controls] source[src='https://unimelbourne.widen.net/content/a1/original/song.mp3'][type='audio/mpeg']", visible: :all
    assert_selector "video[controls] source[src='https://unimelbourne.widen.net/content/v1/original/film']", visible: :all
    assert_no_selector "video source[type]", visible: :all
  end
end
