# frozen_string_literal: true

require "test_helper"

# "Stories from the collection" on the record page (docs/collection-stories.md): drawn from the reviewed data file only, for a record
# whose accession number AND collection match a story's; never a count; never fetched from another site while the page is built.
class RecordCollectionStoriesTest < ActionDispatch::IntegrationTest
  def record_id(accession, collection)
    params = { q: "accession_number_ssim:\"#{accession}\"", fq: "collection_ssim:\"#{collection}\"", fl: "id", rows: 1 }
    Blacklight.default_index.connection.get("select", params: params).dig("response", "docs").first&.fetch("id")
  end

  test "a record with a matched story shows the section: an h2, the story as an h3 card linking to it, and no count" do
    needs_solr
    id = record_id("00.0039", "Grainger Museum Collection") or skip "the Bridgeport baton (00.0039) is not in this index"

    get "/catalog/#{id}"

    assert_response :success
    assert_select "section#collection-stories[aria-labelledby=collection-stories-heading]" do
      assert_select "h2#collection-stories-heading", text: I18n.t("nexus_ccs.collection_stories.heading")
      assert_select "article.collection-story--feature h3.collection-story__title a.collection-story__link[href='/browse/stories/bridgeport-presentation-baton']", text: "Bridgeport Presentation Baton"
      assert_select ".collection-story__source", text: "Grainger Museum"
      assert_select "img.collection-story__image[loading=lazy]"
    end
    section = css_select("#collection-stories").first.text
    assert_no_match(/\d/, section, "no number of stories or records in the section")
  end

  test "the stories come before the Related records, inside the record (Dean, 7 Dec 2026)" do
    needs_solr
    id = record_id("00.0039", "Grainger Museum Collection") or skip "the Bridgeport baton (00.0039) is not in this index"

    get "/catalog/#{id}"

    stories, related = response.body.index('id="collection-stories"'), response.body.index('class="record-related"')
    skip "no Related records for this record in this index" unless related
    assert stories && stories < related, "Stories from the collection is drawn above Related records"
  end

  test "a record the record-story map links to a story shows it, opening the story's page on this site" do
    needs_solr
    id = record_id("1970.0123", "Grainger Museum Collection") or skip "The Little Mermaid (1970.0123) is not in this index"
    skip "this index has the older record ids (#{id}); the map names the University index's (emu_mc-401447)" unless id == "emu_mc-401447"

    get "/catalog/#{id}"

    assert_select "#collection-stories a[href='/browse/stories/thousands-of-sea-miles-and-water-as-metaphor']",
                  text: "Thousands of sea miles and water as metaphor"
    assert_select "#collection-stories", text: /Archives and Special Collections/
  end

  test "a record with no matched story has no section" do
    needs_solr
    id = record_id("00.0001", "Grainger Museum Collection") or skip "00.0001 is not in this index"

    get "/catalog/#{id}"

    assert_response :success
    assert_select "#collection-stories", count: 0
  end

  test "the record page reads only the data file: no other site is fetched while it is built" do
    needs_solr
    id = record_id("00.0039", "Grainger Museum Collection") or skip "the Bridgeport baton (00.0039) is not in this index"
    fetcher = CollectionStories::Fetcher.singleton_class
    fetcher.alias_method :original_call, :call
    fetcher.define_method(:call) { |*| raise "the record page fetched a story site" }

    get "/catalog/#{id}"

    assert_response :success
    assert_select "#collection-stories"
  ensure
    if fetcher&.method_defined?(:original_call)
      fetcher.alias_method :call, :original_call
      fetcher.remove_method :original_call
    end
  end
end
