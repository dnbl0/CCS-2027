# frozen_string_literal: true

# A story card's standfirst when a story has no summary of its own (decision 27): its first sentence or two, up to LIMIT
# characters; a first sentence longer than that is cut at a word, with an ellipsis. Spaces and line breaks are tidied. Nil for no text.
module Standfirst
  LIMIT = 160

  def self.from(text, limit: LIMIT)
    clean = text.to_s.gsub(/\s+/, " ").strip
    return if clean.empty?

    sentences = clean.scan(/[^.!?]+[.!?]+["'’”)]*|[^.!?]+\z/).map(&:strip)
    fitting = sentences.each_with_object([]) do |sentence, kept|
      break kept if (kept + [ sentence ]).join(" ").length > limit
      kept << sentence
    end
    return fitting.join(" ") if fitting.any?

    "#{clean[0, limit].sub(/\s+\S*\z/, '').sub(/[,;:\s]+\z/, '')}…"
  end
end
