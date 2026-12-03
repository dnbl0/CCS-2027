# Blacklight's remove icon (the X on filter pills and the sidebar's chosen values) is the site's one X, NexusCcs::Icons::CloseComponent,
# so it matches the search-term tags and every Close button.
Rails.application.config.to_prepare do
  Blacklight::Icons::RemoveComponent.svg = NexusCcs::Icons::CloseComponent.svg
end
