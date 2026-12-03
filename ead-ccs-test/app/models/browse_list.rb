# frozen_string_literal: true

# What one Browse page (collections, named collections) shows: its entries (value, count, the search it opens, and its own page), for the
# chosen letter or the words typed in the filter box, or the most common ones when neither is chosen. A letter that is not one of the
# list's (a hand-edited address) is no letter. A long list is paged (PAGE_SIZE).
class BrowseList
  Entry = Data.define(:label, :count, :query, :path)
  PAGE_SIZE = 120

  def initialize(hub, letter: nil, filter: nil, page: nil, connection: nil)
    @hub = hub
    @all = BrowseHubs.values(hub, connection)
    @letter = letter.to_s.upcase if letters.include?(letter.to_s.upcase)
    @filter = filter.to_s.squish.first(80).presence
    @page = page.to_i
  end

  attr_reader :hub, :letter, :filter

  def available? = !@all.nil?

  def letters = @letters ||= available? ? BrowseHubs.letters(@all) : []

  # Everything the page lists, before paging: [[value, count], ...]
  def chosen
    list = @all
    list = list.select { |value, _count| Browse::Slug.fold(value).include?(Browse::Slug.fold(filter)) } if filter
    return BrowseHubs.for_letter(list, letter) if letter

    filter ? list : list.first(BrowseHubs::MOST_RECORDS)
  end

  def paged? = (letter || filter) && chosen.size > PAGE_SIZE

  def pages = [ (chosen.size.to_f / PAGE_SIZE).ceil, 1 ].max

  def page = paged? ? @page.clamp(1, pages) : 1

  def entries
    return [] unless available?

    shown = paged? ? chosen.slice((page - 1) * PAGE_SIZE, PAGE_SIZE) : chosen
    shown.map { |value, count| Entry.new(value, count, BrowseHubs.query(hub.field, value), BrowseHubs.value_path(hub, value)) }
  end

  # "Most records" when no letter is chosen
  def heading
    return "Matching “#{filter}”" if filter && !letter
    return "Starting with #{letter == BrowseHubs::OTHER_LETTER ? 'a number or sign' : letter}" if letter

    "Most records"
  end

  def total = available? ? @all.size : 0

  # "Showing 1–120 of 312": the first and last shown, and how many are chosen
  def range
    size = chosen.size
    first = size.zero? ? 0 : (page - 1) * PAGE_SIZE + 1
    [ first, [ page * PAGE_SIZE, size ].min, size ]
  end

  # A value's number of records (every record, as the list counts them), nil when the list does not have it
  def count_of(label)
    @counts ||= Array(@all).to_h { |value, count| [ value.to_s.downcase, count ] }
    @counts[label.to_s.downcase]
  end
end
