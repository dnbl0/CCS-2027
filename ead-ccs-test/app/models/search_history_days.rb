# frozen_string_literal: true

# The Search History page groups a visitor's searches by the day they were made, so a few days of searching stay easy
# to navigate (CCS-206). A day is a Melbourne day (config.time_zone).
module SearchHistoryDays
  # One day of the history: its heading ("Today", "Yesterday", "2 days ago"), the date to show beside it, and its searches.
  Day = Struct.new(:label, :date, :searches)

  # A day shows this many searches; the rest are behind "Show more" (CCS-206: "the past few searches")
  VISIBLE_PER_DAY = 5

  # How many past terms the "Search again" shortcuts offer (CCS-206: "the past few searches")
  RECENT_TERMS = 5

  # searches: anything with a created_at, newest first. Returns [Day, ...], newest day first.
  def self.group(searches, now: Time.zone.now)
    today = now.to_date

    searches.group_by { |search| search.created_at.in_time_zone.to_date }
            .sort_by { |day, _| day }.reverse
            .map { |day, entries| Day.new(label(day, today), day, entries) }
  end

  # The last few different search terms, newest first, one entry (the newest search that used the term) for each.
  # searches: anything with query_params, newest first. A search with no term (only filters) has none to offer.
  def self.recent_terms(searches, limit: RECENT_TERMS)
    searches.select { |search| term(search).present? }
            .uniq { |search| term(search).downcase }
            .first(limit)
  end

  def self.term(search) = normalise(search.query_params)["q"].to_s.strip

  # A search with no Digital asset choice is saved as asked, then redirected to the same search with "With a digital asset"
  # applied (SearchDefaults), which is saved too. The visitor made one search, so the one they were not shown is hidden.
  # searches: anything with query_params (Blacklight's Search rows).
  def self.without_redirected(searches)
    all = searches.map { |search| normalise(search.query_params) }

    searches.reject do |search|
      decision = SearchDefaults.decide(normalise(search.query_params), html: true, get: true, catalog: true)
      decision&.first == :search && all.include?(normalise(decision.last))
    end
  end

  # The history entries without_redirected hides for this search: the ones a default-filter redirect turned into it.
  # Deleting a search takes them out too, or they would show up in its place.
  def self.redirect_origins(searches, search)
    target = normalise(search.query_params)

    searches.select do |other|
      decision = SearchDefaults.decide(normalise(other.query_params), html: true, get: true, catalog: true)
      decision&.first == :search && normalise(decision.last) == target
    end
  end

  def self.normalise(params) = params.to_h.deep_stringify_keys

  def self.label(day, today)
    case day
    when today then "Today"
    when today - 1 then "Yesterday"
    else "#{(today - day).to_i} days ago"
    end
  end
end
