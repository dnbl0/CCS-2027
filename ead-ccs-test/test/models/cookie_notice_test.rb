require "test_helper"

# The list of every cookie the site sets (CookieNotice), shown on /privacy. The notice is the University's own (cookie_consent.js).
class CookieNoticeTest < ActiveSupport::TestCase
  test "the list names the session, the Acknowledgement of Country and the University notice's own consent cookie, each with wording" do
    assert_equal %w[_ccs_session country_acknowledged cc_cookie], CookieNotice.essential.map(&:name)
    CookieNotice.essential.each do |cookie|
      assert I18n.exists?("nexus_ccs.cookie_notice.cookies.#{cookie.key}.purpose"), cookie.key
      assert I18n.exists?("nexus_ccs.cookie_notice.cookies.#{cookie.key}.lifetime"), cookie.key
    end
  end

  test "the consent cookie is the one the notice's script writes" do
    assert_includes File.read(Rails.root.join("app/javascript/cookie_consent.js")), %(name: "#{CookieNotice::CONSENT_COOKIE}")
  end

  test "the site sets no optional cookie" do
    assert_empty CookieNotice.optional
  end
end
