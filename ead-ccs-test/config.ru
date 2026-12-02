# This file is used by Rack-based servers to start the application.

require_relative "config/environment"

# As the 2027 sub site of the 2026 site, the app answers under RAILS_RELATIVE_URL_ROOT ("/2027"): route helpers then add the
# prefix from the request, asset helpers from config.relative_url_root (Rails reads the same variable). See SitePrefix.
root = SitePrefix.root
if root.empty?
  run Rails.application
else
  map(root) { run Rails.application }
end
Rails.application.load_server
