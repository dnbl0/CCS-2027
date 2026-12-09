class ApplicationController < ActionController::Base
  # Adds a few additional behaviors into the application controller
  include Blacklight::Controller
  # Blacklight's own search history: it records each search in session[:history] and #searches_from_history lists them (newest
  # first). Every page that offers the visitor's past searches (the Recent searches button, the Search History page) asks it
  # rather than reading the session itself.
  include Blacklight::SearchContext
  helper_method :searches_from_history
  include CountryAcknowledgement
  include GuestBookmarks
  helper_method :saved_records_count
  layout :determine_layout if respond_to? :layout

  # Only allow modern browsers supporting webp images, web push, badges, import maps, CSS nesting, and CSS :has.
  allow_browser versions: :modern

  # Changes to the importmap will invalidate the etag for HTML responses
  stale_when_importmap_changes
end
