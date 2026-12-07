# frozen_string_literal: true

require "test_helper"

# "You may also like" on a story page (Stories.related): the other stories, most like this one first.
class StoriesRelatedTest < ActiveSupport::TestCase
  def story(title, site:, date: nil)
    Stories::Story.new(slug: title.downcase.gsub(/[^a-z0-9]+/, "-"), title: title, summary: "", hero: nil, author: nil, date: date,
                       body: "", category: site, image: nil, source: nil, records: [], html: true, draft: false)
  end

  test "related stories: those about the same records first, then those from the same site, then the rest, newest first" do
    with = ->(story, records) { story.with(records: records) }
    this = with.call(story("Hats off to Grainger", site: "Grainger Museum"), %w[emu_mc-1 emu_mc-2])
    others = [ story("Newest elsewhere", site: "Museums Victoria", date: Date.new(2025, 1, 1)),
               story("Same site", site: "Grainger Museum", date: Date.new(2024, 1, 1)),
               with.call(story("Same record", site: "Museums Victoria", date: Date.new(2020, 1, 1)), %w[emu_mc-2]), this ]

    assert_equal [ "Same record", "Same site", "Newest elsewhere" ], Stories.related(this, others).map(&:title)
  end
end
