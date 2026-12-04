# frozen_string_literal: true

require "test_helper"
require "view_component/test_helpers"
require "capybara/minitest"

# The record page's Related records: their own section, headed, with up to four records drawn as the search results' card
# (ResultCardComponent), so a record looks the same here as in the results.
class RelatedRecordsComponentTest < ActiveSupport::TestCase
  include ViewComponent::TestHelpers
  include Capybara::Minitest::Assertions

  def page = Capybara::Node::Simple.new(rendered_content)

  def document_with_matches(ids)
    body = { "response" => { "numFound" => 1, "start" => 0, "docs" => [ { "id" => "rec-1" } ] },
             "moreLikeThis" => { "rec-1" => { "numFound" => ids.size, "start" => 0, "docs" => ids.map { |id| { "id" => id, "title_tsim" => [ "Title #{id}" ], "creator_ssim" => [ "Maker #{id}" ] } } } } }
    Blacklight::Solr::Response.new(body, {}, blacklight_config: CatalogController.blacklight_config).documents.first
  end

  # On the record page, as there: @document is the record (the cards' Save controls read the visitor's bookmarks for it and its related)
  def render_for(document)
    with_controller_class(CatalogController) do
      with_request_url("/catalog/rec-1") do
        vc_test_controller.instance_variable_set(:@document, document)
        render_inline(NexusCcs::RelatedRecordsComponent.new(document: document))
      end
    end
  end

  test "its own section, headed Related records" do
    render_for(document_with_matches(%w[a b c d e]))

    assert_selector "section.record-related[aria-labelledby='related-records-heading']"
    assert_selector "section.record-related h2#related-records-heading", text: "Related records"
  end

  test "four records as the search results' card, each titled one level under the section's heading" do
    render_for(document_with_matches(%w[a b c d e]))

    assert_selector "ul.record-related__list > li.record-related__item", count: 4
    assert_selector ".record-related__item article.result-card", count: 4
    assert_selector ".result-card h3 a[href$='/catalog/a']", text: "Title a"
    assert_selector ".result-card .result-card__lines li", text: "Maker a"
    assert_no_selector ".result-card h2, .result-card h4"
  end

  test "nothing at all when there are no related records" do
    render_for(document_with_matches([]))

    assert_no_selector "section"
  end
end
