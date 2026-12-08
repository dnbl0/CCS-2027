# frozen_string_literal: true

module Stories
  # The Stories page's list (after the Met's Perspectives and Art UK's Stories, which narrow by words and by topic, twelve to a page):
  # the stories, newest first as Stories.all gives them, narrowed by every word of a query (in the title, summary, site or text) and by
  # the site a story is from (its category: "Grainger Museum", "Museums Victoria"). With nothing narrowing it, the newest story with a
  # picture and a summary is the feature on the first page and the rest follow; narrowed, there is no feature. Pages hold PER stories (Kaminari, so the page links are
  # Blacklight's own, kaminari/blacklight).
  class Listing
    PER = 12

    # A site to narrow the list by, with how many of the stories (as the words narrow them) are from it
    Site = Data.define(:name, :slug, :count)

    # picture: whether a story's picture may really be shown (its own, else its record's, by the record's access and sensitivity
    # rules); the page gives the tiles' rule, a test a lambda. The feature is chosen with it.
    FEATURE_CANDIDATES = 24

    # sort: "newest" (the default; Stories.all's order) or "title" (A to Z, with no feature)
    SORTS = %w[newest title].freeze

    def initialize(stories, query: nil, site: nil, page: nil, picture: ->(_story) { true }, sort: nil)
      @picture = picture
      @sort = SORTS.include?(sort.to_s) ? sort.to_s : SORTS.first
      @stories = stories
      @query = query.to_s.strip
      @site_slug = site.to_s.strip.presence
      @page_number = [ page.to_i, 1 ].max
    end

    attr_reader :query, :sort

    def narrowed? = @query.present? || @site_slug.present?

    # The sites of the stories the words leave, most stories first, then by name
    def sites
      @sites ||= matching.group_by(&:category).reject { |name, _| name.blank? }
                         .map { |name, list| Site.new(name: name, slug: name.parameterize, count: list.size) }
                         .sort_by { |site| [ -site.count, site.name ] }
    end

    # The site the list is narrowed to, or nil (also for a slug no story has)
    def site = @site_slug && sites.find { |candidate| candidate.slug == @site_slug }

    def results
      @results ||= begin
        found = @site_slug ? matching.select { |story| site && story.category == site.name } : matching
        sort == "title" ? found.sort_by { |story| story.title.downcase } : found
      end
    end

    def total = results.size

    # The newest story with a summary and a picture that may be shown (lead), on the first page of the whole list only
    def featured = (lead unless narrowed? || sort == "title" || @page_number > 1)

    # This page's stories, leaving out the feature (a Kaminari array, for the page links). The feature only exists in the
    # whole list newest first, and it stays out of every page of that list so no story shows twice.
    def page
      @page ||= Kaminari.paginate_array(narrowed? || sort == "title" ? results : results - [ lead ]).page(@page_number).per(PER)
    end

    private

    # The newest story with a summary and a picture that may be shown, else the newest with such a picture, else the newest
    def lead
      @lead ||= begin
        candidates = results.first(FEATURE_CANDIDATES)
        shown = candidates.select { |story| @picture.call(story) }
        shown.find { |story| story.summary.present? } || shown.first || results.first
      end
    end

    def matching
      @matching ||= begin
        words = @query.downcase.split
        words.empty? ? @stories : @stories.select { |story| words.all? { |word| text(story).include?(word) } }
      end
    end

    def text(story) = (@text ||= {})[story.slug] ||= story.search_text
  end
end
