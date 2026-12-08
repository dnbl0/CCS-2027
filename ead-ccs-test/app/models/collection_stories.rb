# frozen_string_literal: true

require "yaml"

# "Stories from the collection" on a record page: short articles a University collection's own website has published about an
# object (the Grainger Museum's "From the collection" first). The stories are harvested offline (bin/rails stories:harvest,
# CollectionStories::Harvester) into a reviewed data file, config/collection_stories.yml; the record page reads only that file and
# never fetches another site. Museums Victoria's stories about University objects (scripts/museums-victoria/) have their own file,
# config/collection_stories_museums_victoria.yml, so a Grainger harvest never overwrites them; both are read together, then the
# record-story map's (RecordStoryMap: articles and blog posts that name a record). A harvested story belongs on a record only when
# the record's accession number AND collection both match the story's, exactly; a mapped story, on the records the map names. The file's "unmatched" list is for a curator and is never shown. docs/collection-stories.md explains it.
class CollectionStories
  PATH = Rails.root.join("config/collection_stories.yml")
  MUSEUMS_VICTORIA_PATH = Rails.root.join("config/collection_stories_museums_victoria.yml")
  SOURCES_PATH = Rails.root.join("config/collection_story_sources.yml")

  class FetchError < StandardError; end

  MONTHS = Date::MONTHNAMES.compact.map(&:downcase).freeze

  # One story. Besides what the record page shows (title, picture, summary, site), each has its own page on this site at
  # /stories/<slug> (Stories.from_collection): its text (body, HTML; only Museums Victoria's for now), author, picture caption and
  # credit, licence, the records it is about (record_ids) and a date when the source gives one.
  Story = Data.define(:title, :url, :image_url, :summary, :site, :collection, :accession_numbers, :slug, :image_alt, :image_caption,
                      :image_credit, :author, :licence, :licence_url, :body, :record_ids, :date, :excerpts) do
    # A story needs an https address, a title, and the records it is about: a collection with accession numbers, or record ids
    # (the record-story map's)
    def self.from(entry)
      url = https(entry["url"])
      return unless url && entry["title"].present? && (entry["collection"].present? || Array(entry["record_ids"]).any?)

      new(title: entry["title"].to_s, url: url, image_url: https(entry["image_url"]), summary: entry["summary"].to_s,
          site: entry["site"].to_s, collection: entry["collection"].to_s, accession_numbers: Array(entry["accession_numbers"]).map(&:to_s),
          slug: slug(entry["slug"].presence || entry["title"]), image_alt: entry["image_alt"].to_s, image_caption: entry["image_caption"].to_s,
          image_credit: entry["image_credit"].to_s, author: entry["author"].to_s.presence, licence: entry["licence"].to_s.presence,
          licence_url: https(entry["licence_url"]), body: entry["body"].to_s.presence, record_ids: Array(entry["record_ids"]).map(&:to_s),
          date: date(entry["date"], url), excerpts: entry.fetch("excerpts", {}).to_h { |id, text| [ id.to_s, text.to_s ] })
    end

    # The story's page on this site
    def path = SitePrefix.routes.story_path(slug)

    # What a card says the story is about: its summary, else its first sentences (Standfirst)
    def standfirst = summary.presence || Standfirst.from(ActionController::Base.helpers.strip_tags(body.to_s))

    # The words of the story that name this record (the record-story map's excerpt), or nil: why the story is on its page
    def excerpt_for(record_id) = excerpts[record_id.to_s].presence

    # The site and the last part of the address: one story at two addresses of its site (the Grainger Museum's
    # ".../from-the-collection/from-the-collection-july-2017" and ".../news/from-the-collection-july-2017") is one story. A file
    # (".../1378726/news.pdf") keeps its whole path: the magazine has a news.pdf in every issue's folder.
    def page_key
      uri = URI.parse(url)
      last = uri.path.split("/").reject(&:empty?).last.to_s
      [ uri.host, File.extname(last).empty? ? last : uri.path ]
    end

    # Lower-case words joined by hyphens (Stories::SLUG), as scripts/museums-victoria/build_harvested_rows.py writes them
    def self.slug(text)
      I18n.transliterate(text.to_s.tr("’", "'")).downcase.gsub("&", " and ").gsub(/[^a-z0-9]+/, "-").delete_prefix("-").delete_suffix("-")
    end

    # A date in the entry, else the month the Grainger Museum's address names (".../from-the-collection-july-2017")
    def self.date(value, url)
      return value if value.is_a?(Date)
      return Date.parse(value.to_s) if value.present?

      month, year = url.match(/-(#{MONTHS.join('|')})-(\d{4})\z/)&.captures
      Date.new(year.to_i, MONTHS.index(month) + 1, 1) if month
    rescue Date::Error
      nil
    end

    # Only an https address with a host is linked or loaded (the file is reviewed, but a slip must not become a script link)
    def self.https(value)
      uri = URI.parse(value.to_s)
      uri.to_s if uri.is_a?(URI::HTTPS) && uri.host.present?
    rescue URI::Error
      nil
    end
  end

  # The harvested stories, then the record-story map's (RecordStoryMap), which adds no story already harvested
  def self.default = @default ||= load(PATH, MUSEUMS_VICTORIA_PATH, more: RecordStoryMap.entries)

  # The stories of every file, in order, then any more entries. An unreadable, missing or malformed file is logged and adds no
  # stories: it never breaks a record page
  def self.load(*paths, more: [])
    new("stories" => paths.flat_map { |path| Array(read(path)["stories"]) } + more)
  end

  def self.read(path)
    data = YAML.safe_load_file(path)
    data.is_a?(Hash) ? data : {}
  rescue StandardError => e
    Rails.logger.warn("CollectionStories: #{path} not read (#{e.class}: #{e.message})")
    {}
  end
  private_class_method :read

  def initialize(data)
    @index = Hash.new { |hash, key| hash[key] = [] }
    @by_record = Hash.new { |hash, key| hash[key] = [] }
    @stories = Array(data["stories"]).filter_map { |entry| Story.from(entry) }.uniq(&:slug).uniq(&:page_key)
    @stories.each do |story|
      story.accession_numbers.each { |number| @index[[ story.collection, number ]] << story }
      story.record_ids.each { |id| @by_record[id] << story } if story.accession_numbers.empty?
    end
  end

  # Every story, each once, in the files' order
  attr_reader :stories

  # The stories about this record, each once, in the file's order
  def for(document)
    collections = Array(document["collection_ssim"]).map(&:to_s)
    numbers = Array(document["accession_number_ssim"]).map { |number| number.to_s.strip }
    by_number = collections.product(numbers).flat_map { |key| @index.fetch(key, []) }
    (by_number + @by_record.fetch(document.id.to_s, [])).uniq(&:url)
  end
end
