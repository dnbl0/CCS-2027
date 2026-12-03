require "test_helper"
require "view_component/test_helpers"
require "capybara/minitest"

# One X across the site (Dean, 3 Dec 2026): the design's close icon (NexusCcs::Icons::CloseComponent, from the search banner's tags in
# Figma 263:5579) in every control that removes or closes something: search-term tags, filter pills and the sidebar's chosen values
# (Blacklight's remove icon), the search overlay, the phone filter drawer and menu, and the dialogs' Close buttons.
class CloseIconTest < ActiveSupport::TestCase
  include ViewComponent::TestHelpers
  include Capybara::Minitest::Assertions

  APP = Rails.root.join("app")

  def page = Capybara::Node::Simple.new(rendered_content)
  def close_paths = page.all("svg path", visible: :all).map { |path| path[:d] }

  test "Blacklight's remove icon (filter pills, chosen filter values) is the design's close icon" do
    render_inline(Blacklight::Icons::RemoveComponent.new(aria_hidden: true))
    assert_equal [ NexusCcs::Icons::CloseComponent::PATH ], close_paths
    assert_selector "svg[fill=currentColor]", visible: :all
  end

  test "a search-term tag's remove link draws the same icon, inline so it takes the link's colour" do
    with_controller_class(CatalogController) do
      with_request_url("/catalog?q=art") { render_inline(NexusCcs::SearchTermTagsComponent.new(query: "art OR skull")) }
    end
    assert_no_selector ".search-terms__remove img"
    assert_equal [ NexusCcs::Icons::CloseComponent::PATH ] * 2, close_paths
  end

  test "no template draws an X of its own, and the dialogs' Close mask is the same icon" do
    templates = Dir[APP.join("{components,views}/**/*.{erb,rb}")].reject { |file| file.end_with?("icons/close_component.rb") }
    drawn = templates.select { |file| File.read(file).match?(/bi-x-lg|icon-tag-remove|<line x1="(5|6|18|19)" y1="(5|6)"/) }
    assert_empty drawn.map { |file| file.delete_prefix("#{APP}/") }

    modal = File.read(APP.join("assets/stylesheets/components/modal.css"))
    assert_includes modal, ERB::Util.url_encode(NexusCcs::Icons::CloseComponent::PATH).gsub("%20", " ")
  end
end
