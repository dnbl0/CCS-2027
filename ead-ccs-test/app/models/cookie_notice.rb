# frozen_string_literal: true

# Every cookie the site sets, for the Cookies section of /privacy. The notice itself is the University of Melbourne's own
# (cookie_consent.js, Dean 4 Dec 2026), which replaced the site's CCS-471 bar.
#
# ESSENTIAL is the honest list of every cookie set today. A test (test/integration/cookie_notice_test.rb) fails when a page sets a
# cookie that is not named here, so the list cannot drift from the app. The University's notice keeps the visitor's answer in its
# own cookie, CONSENT_COOKIE (set by the browser script, not the server), which is listed too.
#
# OPTIONAL is empty: the site sets no advertising, personalisation or analytics cookie, so the notice's categories switch nothing
# on or off here. Code that ever sets such a cookie must first check the visitor's choice in CONSENT_COOKIE and add it here.
module CookieNotice
  CONSENT_COOKIE = "cc_cookie"

  Cookie = Struct.new(:key, :name, keyword_init: true)

  ESSENTIAL = [
    Cookie.new(key: "session", name: "_ccs_session"),
    Cookie.new(key: "country", name: "country_acknowledged"),
    Cookie.new(key: "consent", name: CONSENT_COOKIE)
  ].freeze

  OPTIONAL = [].freeze

  module_function

  def essential = ESSENTIAL

  def optional = OPTIONAL
end
