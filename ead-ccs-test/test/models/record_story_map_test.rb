# frozen_string_literal: true

require "test_helper"
require "csv"

# The record-story map (data/record-story-map.csv, made by the 2026 repository's map_records_to_stories.py): which stories name
# which records. A story is an article or blog post on a University of Melbourne website, or a Museums Victoria article (Dean,
# 7 Dec 2026). Its stories join "Stories from the collection" on the records they name.
class RecordStoryMapTest < ActiveSupport::TestCase
  HEADERS = %w[record_id record_path accession_number record_title story_title story_url story_site story_type match_basis
               matched_text text_source excerpt].freeze

  def map_file(*rows)
    file = Tempfile.new([ "record-story-map", ".csv" ])
    file.write(CSV.generate { |csv| csv << HEADERS; rows.each { |row| csv << HEADERS.map { |h| row[h.to_sym] } } })
    file.close
    file.path
  end

  def row(record_id, title, url, site: "library.unimelb.edu.au/asc (ASC blog)", type: "blog")
    { record_id: record_id, story_title: title, story_url: url, story_site: site, story_type: type }
  end

  def doc(id) = SolrDocument.new("id" => id, "accession_number_ssim" => [ "1990.0007.000.000" ], "collection_ssim" => [ "University Art Collection" ])

  def stories(*rows) = CollectionStories.new("stories" => CollectionStories::RecordStoryMap.entries(map_file(*rows)))

  test "a record has the stories the map links to its id, with the site's own name" do
    found = stories(row("emu_mc-9539", "Tim Jones: The Phantom and the City", "https://blogs.unimelb.edu.au/tim-jones")).for(doc("emu_mc-9539"))

    assert_equal [ "Tim Jones: The Phantom and the City" ], found.map(&:title)
    assert_equal "https://blogs.unimelb.edu.au/tim-jones", found.first.url
    assert_equal "Archives and Special Collections", found.first.site
    assert_equal [ "emu_mc-9539" ], found.first.record_ids
    assert_empty stories(row("emu_mc-9539", "Tim Jones", "https://potter.example/t")).for(doc("emu_mc-1"))
  end

  test "one story naming several records is one story, on each of them" do
    url = "https://museumsandcollections.unimelb.edu.au/__data/assets/pdf_file/0001/1/brown.pdf"
    set = stories(row("emu_mc-5074", "Joseph Brown", url, site: "collections-magazine", type: "magazine-article"),
                  row("emu_mc-12665", "Joseph Brown", url, site: "collections-magazine", type: "magazine-article"))

    assert_equal 1, set.stories.size
    assert_equal %w[emu_mc-5074 emu_mc-12665], set.stories.first.record_ids
    assert_equal [ "Joseph Brown" ], set.for(doc("emu_mc-12665")).map(&:title)
  end

  test "two stories with one title each have their own address" do
    set = stories(row("emu_mc-2", "High drama and comedy", "https://m.example/a.pdf"), row("emu_mc-3", "High drama and comedy", "https://m.example/b.pdf"))

    assert_equal [ "high-drama-and-comedy", "high-drama-and-comedy-2" ], set.stories.map(&:slug)
  end

  test "only articles and blog posts are stories: an exhibition page, a newsletter or a news round-up in the map is never shown" do
    set = stories(row("emu_mc-1", "The Score", "https://potter-museum.unimelb.edu.au/the-score", site: "potter", type: "exhibition"),
                  row("emu_mc-1", "Museums and Collections e-news June 2021", "https://eepurl.com/hgJBX1", site: "e-news", type: "e-news"),
                  row("emu_mc-1", "News from the collections (Issue 25)", "https://m.example/news.pdf", site: "collections-magazine", type: "magazine-news"),
                  row("emu_mc-1", "Thousands of sea miles", "https://blogs.unimelb.edu.au/sea"))

    assert_equal [ "Thousands of sea miles" ], set.for(doc("emu_mc-1")).map(&:title)
  end

  test "a story already harvested under another address of the same site is shown once, as harvested" do
    harvested = { "title" => "Hirschfield Mack", "url" => "https://grainger.unimelb.edu.au/from-the-collection/from-the-collection/from-the-collection-july-2017",
                  "site" => "Grainger Museum", "collection" => "Grainger Museum Collection", "accession_numbers" => [ "01.0017" ] }
    mapped = CollectionStories::RecordStoryMap.entries(map_file(row("emu_mc-401141", "From the Collection July 2017",
                                                                    "https://grainger.unimelb.edu.au/news/from-the-collection-july-2017", site: "grainger", type: "news")))
    record = SolrDocument.new("id" => "emu_mc-401141", "accession_number_ssim" => [ "01.0017" ], "collection_ssim" => [ "Grainger Museum Collection" ])

    assert_equal [ "Hirschfield Mack" ], CollectionStories.new("stories" => [ harvested ] + mapped).for(record).map(&:title)
  end

  test "two files with one name in different folders of a site are two stories" do
    set = stories(row("emu_mc-1", "News (Issue 1)", "https://m.example/__data/assets/pdf_file/0007/1378726/news.pdf"),
                  row("emu_mc-2", "News (Issue 2)", "https://m.example/__data/assets/pdf_file/0004/1378804/news.pdf"))

    assert_equal [ "News (Issue 1)", "News (Issue 2)" ], set.stories.map(&:title)
  end

  test "a mapped story has its own page on the site and is listed on /stories with the others (Dean, 7 Dec 2026)" do
    set = stories(row("emu_mc-9539", "Tim Jones: The Phantom and the City", "https://potter-museum.unimelb.edu.au/tim-jones"))
    directory = Dir.mktmpdir

    assert_equal "Tim Jones: The Phantom and the City", Stories.find("tim-jones-the-phantom-and-the-city", directory, collection: set)&.title
    assert_equal [ "Tim Jones: The Phantom and the City" ], Stories.all(directory, collection: set).map(&:title)
  ensure
    FileUtils.remove_entry(directory) if directory
  end

  test "the committed map is read with the other story files" do
    found = CollectionStories.default.for(SolrDocument.new("id" => "emu_mc-401447"))

    assert_includes found.map(&:title), "Thousands of sea miles and water as metaphor"
    assert_equal "Archives and Special Collections", found.find { |story| story.title.start_with?("Thousands") }.site
  end
end
