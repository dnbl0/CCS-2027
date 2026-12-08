require "test_helper"

class SearchHistoryDaysTest < ActiveSupport::TestCase
  Entry = Struct.new(:created_at)

  def now = Time.zone.local(2026, 11, 4, 15, 30)

  test "searches are grouped by the day they were made, newest day first" do
    today = Entry.new(Time.zone.local(2026, 11, 4, 9))
    earlier_today = Entry.new(Time.zone.local(2026, 11, 4, 1))
    yesterday = Entry.new(Time.zone.local(2026, 11, 3, 23, 59))
    last_week = Entry.new(Time.zone.local(2026, 10, 28, 12))

    groups = SearchHistoryDays.group([ today, earlier_today, yesterday, last_week ], now: now)

    assert_equal [ "Today", "Yesterday", "7 days ago" ], groups.map(&:label)
    assert_equal [ Date.new(2026, 11, 4), Date.new(2026, 11, 3), Date.new(2026, 10, 28) ], groups.map(&:date)
    assert_equal [ [ today, earlier_today ], [ yesterday ], [ last_week ] ], groups.map(&:searches)
  end

  test "the order within a day is the order the searches were given" do
    newer = Entry.new(Time.zone.local(2026, 11, 4, 12))
    older = Entry.new(Time.zone.local(2026, 11, 4, 8))

    assert_equal [ newer, older ], SearchHistoryDays.group([ newer, older ], now: now).first.searches
  end

  test "a day is a Melbourne day, not a UTC one" do
    just_after_midnight = Entry.new(Time.zone.local(2026, 11, 4, 0, 30)) # still 3 November in UTC

    assert_equal [ "Today" ], SearchHistoryDays.group([ just_after_midnight ], now: now).map(&:label)
  end

  Query = Struct.new(:query_params, :created_at)

  test "the search a default-filter redirect made is hidden once the redirected search is in the history" do
    redirected = Query.new({ "q" => "skull" }, now)
    filtered = Query.new({ "q" => "skull", "f" => { "has_digital_asset" => [ "with" ] } }, now)
    other = Query.new({ "q" => "violin", "any_assets" => "1" }, now)

    assert_equal [ filtered, other ], SearchHistoryDays.without_redirected([ filtered, redirected, other ])
  end

  test "a search is kept when nothing in the history is its redirected form" do
    bare = Query.new({ "q" => "skull" }, now)

    assert_equal [ bare ], SearchHistoryDays.without_redirected([ bare ])
  end

  test "redirect_origins finds the search a default-filter redirect turned into a given one" do
    redirected = Query.new({ "q" => "skull" }, now)
    filtered = Query.new({ "q" => "skull", "f" => { "has_digital_asset" => [ "with" ] } }, now)
    other = Query.new({ "q" => "violin" }, now)

    assert_equal [ redirected ], SearchHistoryDays.redirect_origins([ filtered, redirected, other ], filtered)
    assert_empty SearchHistoryDays.redirect_origins([ filtered, redirected, other ], other)
  end

  test "days further back are counted: 2 days ago, 4 days ago" do
    entries = [ 2, 4 ].map { |days| Entry.new(now - days.days) }

    assert_equal [ "2 days ago", "4 days ago" ], SearchHistoryDays.group(entries, now: now).map(&:label)
  end

  test "recent_terms offers each different term once, newest first, a few at most" do
    skull = Query.new({ "q" => "skull" }, now)
    violin = Query.new({ "q" => "violin" }, now)
    skull_again = Query.new({ "q" => "Skull ", "f" => { "has_digital_asset" => [ "with" ] } }, now)
    filters_only = Query.new({ "f" => { "has_digital_asset" => [ "with" ] } }, now)

    assert_equal [ skull, violin ], SearchHistoryDays.recent_terms([ skull, filters_only, violin, skull_again ])
    many = (1..8).map { |n| Query.new({ "q" => "term #{n}" }, now) }
    assert_equal 5, SearchHistoryDays.recent_terms(many).size
  end

  test "no searches, no groups" do
    assert_empty SearchHistoryDays.group([], now: now)
  end
end
