# frozen_string_literal: true

require "test_helper"
require "view_component/test_helpers"
require "capybara/minitest"

# The record page's Related records: their own section, headed, with up to four records drawn as the search results' card
# (ResultCardComponent), so a record looks the same here as in the results. Only records with a picture (SolrDocument#more_like_this);
# the list's layout follows how many there are, one to four.
class RelatedRecordsComponentTest < ActiveSupport::TestCase
  include ViewComponent::TestHelpers
  include Capybara::Minitest::Assertions

  def page = Capybara::Node::Simple.new(rendered_content)

  def document_with_matches(ids)
    body = { "response" => { "numFound" => 1, "start" => 0, "docs" => [ { "id" => "rec-1" } ] },
             "moreLikeThis" => { "rec-1" => { "numFound" => ids.size, "start" => 0, "docs" => ids.map { |id| { "id" => id, "title_tsim" => [ "Title #{id}" ], "creator_ssim" => [ "Maker #{id}" ], "thumbnail_path_ssi" => "/media/#{id}.jpg" } } } } }
    Blacklight::Solr::Response.new(body, {}, blacklight_config: CatalogController.blacklight_config).documents.first
  end

  # On the record page, as there: @document is the record (the cards' Save controls read the visitor's bookmarks for it and its related)
  # maker_records: how many records the index holds by a maker (none, unless a test says)
  def render_for(document, maker_records: ->(_maker) { 0 })
    with_controller_class(CatalogController) do
      with_request_url("/catalog/rec-1") do
        vc_test_controller.instance_variable_set(:@document, document)
        render_inline(NexusCcs::RelatedRecordsComponent.new(document: document, maker_records: maker_records))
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

  test "the list says how many cards it holds, one to four, so its layout can follow" do
    { %w[a] => 1, %w[a b] => 2, %w[a b c] => 3, %w[a b c d e] => 4 }.each do |ids, count|
      render_for(document_with_matches(ids))
      assert_selector "ul.record-related__list.record-related__list--#{count} > li", count: count
    end
  end

  test "nothing at all when there are no related records" do
    render_for(document_with_matches([]))

    assert_no_selector "section"
  end

  test "each related card says why it is related, when the records share a maker, collection, subject or kind (decision 27)" do
    body = { "response" => { "numFound" => 1, "start" => 0, "docs" => [ { "id" => "rec-1", "creator_ssim" => [ "Hall, Bernard" ] } ] },
             "moreLikeThis" => { "rec-1" => { "numFound" => 2, "start" => 0, "docs" => [
               { "id" => "a", "title_tsim" => [ "Study for Despair" ], "creator_ssim" => [ "Hall, Bernard" ], "thumbnail_path_ssi" => "/media/a.jpg" },
               { "id" => "b", "title_tsim" => [ "Emu egg" ], "creator_ssim" => [ "Australian" ], "thumbnail_path_ssi" => "/media/b.jpg" } ] } } }
    render_for(Blacklight::Solr::Response.new(body, {}, blacklight_config: CatalogController.blacklight_config).documents.first)

    assert_selector ".record-related__item:nth-child(1) .result-card p.result-card__reason", exact_text: "Same maker: Bernard Hall"
    assert_no_selector ".record-related__item:nth-child(2) .result-card__reason"
  end

  test "the section ends with More by the record's maker, a catalogue search for them, when they have other records (plan step 5)" do
    body = { "response" => { "numFound" => 1, "start" => 0, "docs" => [ { "id" => "rec-1", "creator_ssim" => [ "Hall, Bernard" ] } ] },
             "moreLikeThis" => { "rec-1" => { "numFound" => 1, "start" => 0, "docs" => [
               { "id" => "a", "title_tsim" => [ "Emu egg" ], "thumbnail_path_ssi" => "/media/a.jpg" } ] } } }
    document = Blacklight::Solr::Response.new(body, {}, blacklight_config: CatalogController.blacklight_config).documents.first

    render_for(document, maker_records: ->(maker) { maker == "Hall, Bernard" ? 24 : 0 })
    link = page.find("section.record-related .record-related__more a")
    assert_equal "More by Bernard Hall", link.text
    assert_includes CGI.unescape(link[:href]), "f[creator_ssim][]=Hall, Bernard"

    render_for(document, maker_records: ->(_maker) { 1 })
    assert_no_selector ".record-related__more"
  end
end
