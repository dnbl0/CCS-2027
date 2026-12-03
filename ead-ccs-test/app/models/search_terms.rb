# frozen_string_literal: true

# A search's terms: the parts of the query joined by a capital OR (CCS-34's Boolean search) at the top level, so an OR inside quotes or
# parentheses stays inside its term. The search banner (Figma "searchBanner", 3 Dec 2026) shows each as a removable tag in the search
# field, and new words typed beside them broaden the search ("Add additional search terms to broaden your search"): they become another
# term, joined with OR. A term of several words is wrapped in parentheses when there is more than one, so "art deco" OR "bauhaus" is
# (art deco) OR bauhaus, never art deco OR bauhaus.
module SearchTerms
  SEPARATOR = " OR "

  module_function

  # [String]: the query's terms, in order, each without its wrapping parentheses
  def split(query)
    text = query.to_s.strip
    return [] if text.empty?

    parts = []
    current = +""
    depth = 0
    quoted = false
    index = 0
    while index < text.length
      char = text[index]
      if !quoted && depth.zero? && text[index, SEPARATOR.length] == SEPARATOR
        parts << current
        current = +""
        index += SEPARATOR.length
        next
      end
      quoted = !quoted if char == '"'
      depth += 1 if !quoted && char == "("
      depth -= 1 if !quoted && char == ")" && depth.positive?
      current << char
      index += 1
    end
    parts << current
    parts.map { |part| unwrap(part.strip) }.reject(&:empty?)
  end

  # The query for these terms
  def join(terms)
    terms = Array(terms).map { |term| term.to_s.strip }.reject(&:empty?)
    return terms.first.to_s if terms.size <= 1

    terms.map { |term| term.match?(/\s/) && !wrapped?(term) && !term.start_with?('"') ? "(#{term})" : term }.join(SEPARATOR)
  end

  # The query with these terms and the words typed beside them (another term, or several if they hold their own OR)
  def add(terms, words)
    join((Array(terms) + split(words)).uniq)
  end

  # The query without its term at this position
  def without(query, position)
    join(split(query).tap { |terms| terms.delete_at(position) })
  end

  # "(a b)" is "a b" when the opening parenthesis closes at the very end
  def unwrap(term)
    wrapped?(term) ? term[1...-1].strip : term
  end

  def wrapped?(term)
    return false unless term.start_with?("(") && term.end_with?(")")

    depth = 0
    term.each_char.with_index do |char, index|
      depth += 1 if char == "("
      depth -= 1 if char == ")"
      return index == term.length - 1 if depth.zero?
    end
    false
  end
end
