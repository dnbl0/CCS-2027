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

    def initialize(stories, query: nil, site: nil, page: nil)
      @stories = stories
      @query = query.to_s.strip
      @site_slug = site.to_s.strip.presence
      @page_number = [ page.to_i, 1 ].max
    end

    attr_reader :query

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
      @results ||= @site_slug ? matching.select { |story| site && story.category == site.name } : matching
    end

    def total = results.size

    # The newest story with a picture and a summary of its own (else the newest), on the first page of the whole list only
    def featured = (lead unless narrowed? || @page_number > 1)

    # This page's stories, leaving out the feature (a Kaminari array, for the page links)
    def page
      @page ||= Kaminari.paginate_array(narrowed? ? results : results - [ lead ]).page(@page_number).per(PER)
    end

    private

    def lead = @lead ||= results.find { |story| story.image && story.summary.present? } || results.first

    def matching
      @matching ||= begin
        words = @query.downcase.split
        words.empty? ? @stories : @stories.select { |story| words.all? { |word| text(story).include?(word) } }
      end
    end

    def text(story)
      @text ||= {}
      @text[story.slug] ||= [ story.title, story.summary, story.category, ActionController::Base.helpers.strip_tags(story.body.to_s) ].join(" ").downcase
    end
  end
end
