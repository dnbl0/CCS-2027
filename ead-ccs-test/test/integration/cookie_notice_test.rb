require "test_helper"
require_relative "../support/stub_records"

# The cookie notice is the University of Melbourne's own (cookie_consent.js, Dean 4 Dec 2026), drawn by its script on every page.
# The server sets only the cookies CookieNotice lists, and /privacy names every one of them.
class CookieNoticePagesTest < ActionDispatch::IntegrationTest
  include StubRecords

  PAGES = %w[/help /about /privacy /accessibility /lists/new].freeze

  def set_cookie_names = Array(response.headers["set-cookie"]).flat_map { |h| h.split("\n") }.map { |line| line.split("=", 2).first.strip }.uniq

  test "every page loads the University's notice: its script and stylesheet, and none of the old bar" do
    PAGES.each do |path|
      get path
      assert_response :success
      assert_match %r{"cookie_consent": "/assets/cookie_consent-[0-9a-f]+\.js"}, response.body, path
      assert_match %r{"vanilla-cookieconsent": "/assets/cookieconsent\.esm-[0-9a-f]+\.js"}, response.body, path
      assert_select "section.cookie-notice", 0, path
    end
    manifest = File.read(Rails.root.join("app/assets/stylesheets/application.css"))
    # the University's styling before the library's, the order unimelb.edu.au loads them (ties go to the library, as there)
    assert_operator manifest.index(%(@import url("vendor/uom_cookie_consent.css");)), :<, manifest.index(%(@import url("vendor/cookieconsent.css");))
  end

  test "the old bar's form is gone" do
    post "/cookie_notice", params: { choice: "acknowledged" }
    assert_response :not_found
  end

  test "the pages set only cookies the list declares" do
    declared = CookieNotice.essential.map(&:name)
    PAGES.each do |path|
      get path
      unexpected = set_cookie_names - declared
      assert_empty unexpected, "#{path} sets #{unexpected.join(", ")}, which /privacy does not declare"
    end
  end

  test "the home page's cookies are declared too" do
    needs_solr
    get "/"
    assert_empty set_cookie_names - CookieNotice.essential.map(&:name)
  end

  test "the privacy page lists every cookie by name, says none is optional, and that the notice is the University's" do
    get "/privacy"
    CookieNotice.essential.each { |cookie| assert_select "#cookies code", text: cookie.name }
    assert_select "#cookies", text: /no optional cookies/i
    assert_select "#cookies", text: /University of Melbourne's own/
  end

  test "in the test environment the notice is off unless a test turns it on; the switch is never written for production" do
    get "/help"
    assert_select "[data-cookie-consent-show-to-bots]", 0
    assert_select "[data-cookie-consent-off]", 1
    assert_includes File.read(Rails.root.join("app/views/layouts/_cookie_notice.html.erb")), "elsif Rails.env.test?"
  end
end
