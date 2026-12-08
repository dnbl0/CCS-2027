# frozen_string_literal: true

require "csv"

class CollectionStories
  # The record-story map, data/record-story-map.csv: which stories (articles and blog posts on the University's websites, such as
  # the Archives and Special Collections blog, Grainger Museum news and the Collections magazine, and Museums Victoria's
  # articles; not exhibition pages or newsletters, Dean, 7 Dec 2026) name which records. It is
  # made in the 2026 repository (ead-ccs-test/script/map_records_to_stories.py, which links a record only when the story names
  # that object: its accession number, or its title beside its maker) and copied here. Each story becomes a collection story
  # entry, one per address, on the records the map links to it (record_ids); it has no picture or summary of its own.
  module RecordStoryMap
    PATH = Rails.root.join("data/record-story-map.csv")

    # The kinds of entry that are stories: articles and blog posts (the Grainger Museum's "news" in the map are its "From the
    # Collection" articles). An exhibition page, a newsletter or a news round-up is never shown, whatever the map holds.
    TYPES = %w[article blog story magazine-article enarrative news].freeze

    # The map's site keys as visitors know the sites
    SITES = {
      "potter" => "Ian Potter Museum of Art",
      "grainger" => "Grainger Museum",
      "collections-magazine" => "University of Melbourne Collections magazine",
      "library.unimelb.edu.au/asc (ASC blog)" => "Archives and Special Collections",
      "collections.museumsvictoria.com.au" => "Museums Victoria"
    }.freeze

    # One entry per story address, in the file's order, with its full text when StoryTexts has it (texts: that file). A missing or
    # unreadable file gives none: it never breaks a record page.
    def self.entries(path = PATH, texts: StoryTexts::PATH)
      full = StoryTexts.load(texts)
      rows = CSV.read(path, headers: true).select { |row| TYPES.include?(row["story_type"]) }.group_by { |row| row["story_url"].to_s }
      rows.map { |url, linked| entry(url, linked).merge(text_fields(full[url])) }.then { |entries| unique_slugs(entries) }
    rescue StandardError => e
      Rails.logger.warn("CollectionStories::RecordStoryMap: #{path} not read (#{e.class}: #{e.message})")
      []
    end

    def self.entry(url, rows)
      first = rows.first
      { "title" => first["story_title"].to_s, "url" => url, "site" => SITES.fetch(first["story_site"].to_s, first["story_site"].to_s),
        "record_ids" => rows.map { |row| row["record_id"].to_s }.uniq }
    end

    # The story's body (HTML) and author, from its full text
    def self.text_fields(text) = text ? { "body" => text.html, "author" => text.author } : {}

    # Two stories with one title (two parts of one magazine interview) each keep an address of their own
    def self.unique_slugs(entries)
      seen = Hash.new(0)
      entries.each do |entry|
        slug = Story.slug(entry["title"])
        seen[slug] += 1
        entry["slug"] = "#{slug}-#{seen[slug]}" if seen[slug] > 1
      end
    end
    private_class_method :entry, :text_fields, :unique_slugs
  end
end
