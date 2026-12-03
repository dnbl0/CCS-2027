require "test_helper"

# Every page has the "2026 | 2027" switch (Dean, 4 Dec 2026), the static error pages in public/ too: Rails serves them when its own
# error page cannot be drawn, and at their own addresses (/2027/404.html). They are plain HTML, so the switch is written into each,
# as the /2027 sub site's: this prototype current, the 2026 site at the host's root.
class StaticPagesVersionSwitchTest < ActiveSupport::TestCase
  PAGES = Dir[Rails.root.join("public/*.html")]

  test "there are static pages to check" do
    assert_operator PAGES.size, :>=, 4
  end

  PAGES.each do |file|
    test "#{File.basename(file)} has the switch, 2027 current" do
      page = Nokogiri::HTML(File.read(file))
      nav = page.at_css(".version-bar nav.site-version[aria-label='Site version']")
      assert nav, "no switch in #{File.basename(file)}"
      links = nav.css("a.site-version__link").to_h { |link| [ link.text.strip[0, 4], link ] }
      assert_equal "/", links.fetch("2026")["href"]
      assert_nil links.fetch("2026")["aria-current"]
      assert_equal "/2027/", links.fetch("2027")["href"]
      assert_equal "true", links.fetch("2027")["aria-current"]
    end
  end
end
