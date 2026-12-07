require "test_helper"

# Pictures that exist only as a small preview: the Library's Digitised Collections repository gives a 150 px thumbnail and nothing
# larger (Dean, 7 Dec 2026: show it at its own size, not stretched)
class SmallPictureTest < ActiveSupport::TestCase
  LIBRARY = "https://minerva-access.unimelb.edu.au/server/api/core/bitstreams/c48aa418-2775-55e7-85d4-dffeaa7b774c/content"

  test "a Digitised Collections thumbnail is small; museum, DAM and this site's own pictures are not" do
    assert SmallPicture.small?(LIBRARY)
    assert_not SmallPicture.small?("https://unimelbourne.widen.net/content/abc/jpeg/x.jpg?w=720&quality=80")
    assert_not SmallPicture.small?("https://victoriancollections.net.au/media/a.jpg")
    assert_not SmallPicture.small?("/digital-assets/thumbs/a.jpg")
    assert_not SmallPicture.small?(nil)
    assert_not SmallPicture.small?("not a url ::")
  end

  test "the class a small picture carries, and none for any other" do
    assert_equal "is-natural-size", SmallPicture.html_class(LIBRARY)
    assert_nil SmallPicture.html_class("/digital-assets/thumbs/a.jpg")
  end

  test "the rule that shows it at its own size comes after every card layout's stylesheet, so it wins over their fill rules" do
    imports = Rails.root.join("app/assets/stylesheets/application.css").read.scan(%r{@import url\("components/([a-z_]+)\.css"\)}).flatten
    %w[result_card card_layout object_cards film_polish card_tiles home_sections cluster stories].each do |layout|
      assert_operator imports.index("natural_size"), :>, imports.index(layout), layout
    end
    css = Rails.root.join("app/assets/stylesheets/components/natural_size.css").read
    assert_match(/img\.is-natural-size \{[^}]*width: auto !important;[^}]*height: auto !important;/m, css)
    assert_match(/img\.is-natural-size \{[^}]*max-width: 100%;[^}]*max-height: 100%;/m, css)
  end
end
