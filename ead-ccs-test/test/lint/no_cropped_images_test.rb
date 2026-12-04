# frozen_string_literal: true

require "test_helper"

# The site owner's standing rule: pictures of cultural objects are shown whole, never cropped (docs/decisions-2027.md). Every
# component stylesheet styles object pictures, so none may use object-fit: cover. Site photographs (the home page banner) live in
# pages/ and are not object pictures.
#
# The one exception, SITE_PHOTOGRAPHS: the University's listing of its collections on the home page (simple-listing__img). Its pictures
# are the University's own photographs of each collection, from museumsandcollections.unimelb.edu.au, not records; that site fills
# each 16:10 frame with background-size: cover, and Dean asked for the same (4 Dec 2026).
class NoCroppedImagesTest < ActiveSupport::TestCase
  SITE_PHOTOGRAPHS = [ ".simple-listing__img" ].freeze

  test "no component stylesheet crops a picture with object-fit: cover" do
    offenders = Rails.root.glob("app/assets/stylesheets/components/**/*.css").flat_map do |path|
      path.each_line.with_index(1).filter_map do |line, number|
        next if line.lstrip.start_with?("/*", "*") || !line.match?(/object-fit:\s*cover/)
        next if SITE_PHOTOGRAPHS.any? { |selector| line.lstrip.start_with?("#{selector} ") }

        "#{path.relative_path_from(Rails.root)}:#{number}"
      end
    end

    assert_empty offenders, "cultural objects are never cropped: use object-fit: contain"
  end

  test "the home page's listing of the collections fills each frame, centred, as the University's own listing does" do
    rule = Rails.root.join("app/assets/stylesheets/components/home_sections.css").read[/^\.simple-listing__img \{[^}]*\}/]

    assert rule, "home_sections.css styles .simple-listing__img"
    assert_match(/object-fit:\s*cover/, rule, "background-size: cover on the University's site; object-fit: cover is its form for an img")
    assert_match(/object-position:\s*50% 50%/, rule, "background-position: 50% 50% on the University's site")
    assert_match(%r{aspect-ratio:\s*16 / 10}, rule)
  end
end
