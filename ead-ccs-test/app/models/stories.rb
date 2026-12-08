# frozen_string_literal: true

require "kramdown"

# Stories (online exhibitions, docs/categories-themes-stories.md): Markdown files in content/stories/*.md with a YAML front matter
# (title, summary, hero, author, date; optional category, and draft: true to keep a story off the list), drawn at
# /stories/<file name>. The stories about collection objects (CollectionStories: the Grainger Museum's and Museums Victoria's) are
# stories of the site too, at /stories/<their slug>, so a visitor reads them here (Stories.from_collection). Two embeds, each alone on its line:
#
#   {{record emu_mc-20882}}                       the record as the site's record card (its picture only when it may be shown)
#   {{search "violin"}}                           four results of that search and a link to all of them
#   {{search "q=violin&f[collection_ssim][]=Grainger Museum Collection" "Violins"}}   a query string and a heading
#
# The Markdown is turned into HTML by kramdown and then sanitised (a short list of tags, links with href only), so a file cannot add
# a script, a style or an event attribute. Spotlight is not used: it needs staff sign-in, which the site does not have.
module Stories
  DIRECTORY = Rails.root.join("content/stories")
  SLUG = /\A[a-z0-9]+(?:-[a-z0-9]+)*\z/
  RECORD_ID = /\A[A-Za-z0-9_.:-]{1,100}\z/
  EMBED = /^[ \t]*\{\{\s*(record|search)\s+(.+?)\s*\}\}[ \t]*$/
  MARK = "CCSSTORYEMBED"
  TAGS = %w[p h2 h3 h4 ul ol li a em strong blockquote code pre hr br].freeze
  ATTRIBUTES = %w[href].freeze
  SEARCH_KEYS = %w[q f range search_field].freeze

  # category: the line over the title (a collection story's source site); image: a picture of the story's own (Image); source:
  # where a collection story was first published (Source); records: the ids of the records it is about; html: the body is HTML
  # (a collection story's), not Markdown; draft: not listed on /stories, though its address works.
  Story = Data.define(:slug, :title, :summary, :hero, :author, :date, :body, :category, :image, :source, :records, :html, :draft) do
    def path = SitePrefix.routes.story_path(slug)
    # wording the collections team has not written yet: kept out of the sitemap until it is
    def placeholder? = title.include?("(placeholder)")
    def parts = Stories.parts(body, html: html)

    # Minutes to read the text this site has of it (200 words a minute), or nil when the page has only a summary and a link out
    def reading_minutes
      return if source && !source.full_text

      words = plain_text.split.size
      [ (words / 200.0).ceil, 1 ].max if words.positive?
    end

    # What a card says the story is about: its summary, else its first sentences (Standfirst)
    def standfirst = summary.presence || Standfirst.from(plain_text)

    # Its title, summary, site and text, lower case, for searching the Stories page (Stories::Listing)
    def search_text = [ title, summary, category, plain_text ].join(" ").downcase

    # Its text without markup (Markdown rendered first, so its syntax is not read as words)
    def plain_text = ActionController::Base.helpers.strip_tags(html ? body.to_s : Kramdown::Document.new(body.to_s).to_html)
  end

  Image = Data.define(:url, :alt, :caption, :credit)

  # full_text: the page has the whole story (else its summary and a link to the source for the rest)
  Source = Data.define(:name, :url, :licence, :licence_url, :full_text) do
    # The magazine's articles are PDF files: their links say so (WCAG 2.4.4, the University's link convention)
    def pdf?
      URI.parse(url.to_s).path.to_s.downcase.end_with?(".pdf")
    rescue URI::Error
      false
    end

    # A link's words to this source, saying "(PDF)" when it is one
    def link_text(text) = pdf? ? I18n.t("nexus_ccs.stories.pdf", link: text) : text
  end

  # An embed: kind :record (value: the id) or :search (value: the search parameters, heading: the strip's heading or nil)
  Embed = Data.define(:kind, :value, :heading)

  # Every story, newest first; stories with no date (Museums Victoria gives none) after them, by title
  def self.all(directory = DIRECTORY, collection: CollectionStories.default)
    written = Dir[File.join(directory, "*.md")].filter_map { |file| load(file) }
    taken = written.map(&:slug)
    stories = written + collection.stories.reject { |story| taken.include?(story.slug) }.map { |story| from_collection(story) }
    stories.sort_by { |story| [ story.date ? 0 : 1, -(story.date&.jd || 0), story.title.downcase ] }
  end

  # The other stories, most like this one first: those about the same records, then those from the same site, each newest first
  def self.related(story, stories)
    others = stories.reject { |other| other.slug == story.slug }
    others.sort_by.with_index { |other, index| [ -(other.records & story.records).size, other.category == story.category ? 0 : 1, index ] }
  end

  # A site's name as short as a chip or a card's kicker needs (the story page keeps the full name)
  SHORT_SITES = { "University of Melbourne Collections magazine" => "Collections magazine" }.freeze

  def self.short_site(name) = SHORT_SITES.fetch(name.to_s, name.to_s)

  def self.find(slug, directory = DIRECTORY, collection: CollectionStories.default)
    return unless slug.to_s.match?(SLUG)

    file = File.join(directory, "#{slug}.md")
    return load(file) if File.file?(file)

    story = collection.stories.find { |item| item.slug == slug }
    from_collection(story) if story
  end

  # A collection story as a story of the site: its own text when the data file has it, else no text (the page shows the summary
  # and links to the source for the rest)
  def self.from_collection(story)
    image = Image.new(url: story.image_url, alt: story.image_alt, caption: story.image_caption, credit: story.image_credit) if story.image_url
    Story.new(slug: story.slug, title: story.title, summary: story.summary, hero: nil, author: story.author, date: story.date,
              body: story.body.to_s, category: story.site.presence, image: image,
              source: Source.new(name: story.site, url: story.url, licence: story.licence, licence_url: story.licence_url, full_text: story.body.present?),
              records: story.record_ids, html: true, draft: false)
  end

  def self.load(file)
    slug = File.basename(file, ".md")
    return unless slug.match?(SLUG)

    text = File.read(file)
    match = text.match(/\A---\s*\n(.*?)\n---\s*\n(.*)\z/m)
    return unless match

    meta = YAML.safe_load(match[1], permitted_classes: [ Date ]) || {}
    Story.new(slug: slug, title: meta.fetch("title").to_s, summary: meta["summary"].to_s, hero: meta["hero"]&.to_s.presence,
              author: meta["author"].to_s.presence, date: (meta["date"].is_a?(Date) ? meta["date"] : Date.parse(meta["date"].to_s)), body: match[2],
              category: meta["category"].to_s.presence, image: nil, source: nil, records: [], html: false, draft: meta["draft"] == true)
  rescue KeyError, Date::Error, Psych::Exception => e
    Rails.logger.warn("Story #{file} skipped: #{e.class}")
    nil
  end

  # The body as [html, embed, html, embed, ...]: sanitised HTML (html_safe) and the embeds in their places
  # A collection story's HTML is only sanitised (it has no embeds)
  def self.parts(markdown, html: false)
    return markdown.present? ? [ sanitize(markdown).html_safe ] : [] if html # rubocop:disable Rails/OutputSafety -- sanitised

    embeds = []
    marked = markdown.gsub(EMBED) do
      embed = parse_embed(Regexp.last_match(1), Regexp.last_match(2))
      next "" unless embed

      embeds << embed
      "\n\n#{MARK}#{embeds.size - 1}\n\n"
    end
    html = sanitize(Kramdown::Document.new(marked, input: "kramdown", auto_ids: false, smart_quotes: %w[lsquo rsquo ldquo rdquo]).to_html)
    html.split(%r{<p>#{MARK}(\d+)</p>}).each_with_index.filter_map do |piece, index|
      index.odd? ? embeds[piece.to_i] : (piece.html_safe if piece.strip.present?) # rubocop:disable Rails/OutputSafety -- sanitised above
    end
  end

  def self.sanitize(html) = Rails::HTML5::SafeListSanitizer.new.sanitize(html, tags: TAGS, attributes: ATTRIBUTES)

  def self.parse_embed(kind, args)
    if kind == "record"
      Embed.new(:record, args, nil) if args.match?(RECORD_ID)
    else
      quoted = args.scan(/"([^"]*)"/).flatten
      return if quoted.empty?

      Embed.new(:search, search_params(quoted.first), quoted[1].presence)
    end
  end

  # Plain words are a keyword search; a query string keeps only the search's own parameters
  def self.search_params(text)
    params = text.include?("=") ? Rack::Utils.parse_nested_query(text).slice(*SEARCH_KEYS) : { "q" => text }
    { "search_field" => "all_fields", "any_assets" => "1" }.merge(params)
  end

  private_class_method :load, :sanitize, :parse_embed, :search_params
end
