# frozen_string_literal: true

require "test_helper"
require "view_component/test_helpers"
require "capybara/minitest"

# Blacklight's More Like This card, with a real heading and the site's words for it
class RelatedRecordsComponentTest < ActiveSupport::TestCase
  include ViewComponent::TestHelpers
  include Capybara::Minitest::Assertions

  def page = Capybara::Node::Simple.new(rendered_content)

  def document_with_matches(ids)
    body = { "response" => { "numFound" => 1, "start" => 0, "docs" => [ { "id" => "rec-1" } ] },
             "moreLikeThis" => { "rec-1" => { "numFound" => ids.size, "start" => 0, "docs" => ids.map { |id| { "id" => id, "title_tsim" => [ "Title #{id}" ] } } } } }
    Blacklight::Solr::Response.new(body, {}, blacklight_config: CatalogController.blacklight_config).documents.first
  end

  def render_for(document)
    with_controller_class(CatalogController) { render_inline(NexusCcs::RelatedRecordsComponent.new(document: document)) }
  end

  test "a section headed Related records that links to each related record" do
    render_for(document_with_matches(%w[a b c d e]))

    assert_selector "section.card[aria-labelledby='related-records-heading']"
    assert_selector "h2#related-records-heading.card-header", text: "Related records"
    assert_selector "li.more_like_this_document a", count: 4
    assert_selector "li.more_like_this_document a[href$='/catalog/a']", text: "Title a"
  end

  test "nothing at all when there are no related records" do
    render_for(document_with_matches([]))

    assert_no_selector "section"
  end
end
