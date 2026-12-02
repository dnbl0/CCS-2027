# frozen_string_literal: true

# Where this app lives on its host. Normally at "/"; as the 2027 sub site of the 2026 site it is mounted at "/2027"
# (RAILS_RELATIVE_URL_ROOT, see config.ru). Route helpers and asset helpers add the prefix themselves; this is for the few
# links written as literal paths ("/help#copyright") and for the session cookie, which must not share the 2026 site's.
module SitePrefix
  module_function

  # "" at the root of the host, "/2027" in the sub site
  def root = ActionController::Base.relative_url_root.to_s.chomp("/")

  # A literal path on this site, inside the sub site when there is one. External and protocol-relative URLs are left as they are.
  def path(href)
    return href unless href.start_with?("/") && !href.start_with?("//")

    "#{root}#{href}"
  end

  # The session cookie's name and path. Both apps sit on one host, so the sub site's cookie has its own name (the 2026 site's
  # session would otherwise be replaced, and its saved records lost) and is sent only to the sub site's pages.
  def session_cookie(root)
    root = root.to_s.chomp("/")
    return { key: "_ccs_session", path: "/" } if root.empty?

    { key: "_ccs#{root.tr('/', '_')}_session", path: root }
  end
end
