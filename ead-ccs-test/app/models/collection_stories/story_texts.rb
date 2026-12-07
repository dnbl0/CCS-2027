# frozen_string_literal: true

require "json"

class CollectionStories
  # The full text of the record-story map's stories, read here rather than on the site that published them (the University and the
  # other publishers gave permission, Dean, 7 Dec 2026). data/record-story-texts.jsonl has one line per story address: url, author
  # and text. The text is the article's own words with its structure restored (made and checked word by word against the published
  # text in the 2026 repository): paragraphs split by blank lines, "## " headings, "> " block quotations, "- " list items, "^N" note marks
  # and a "## Notes" list of "N. text" lines. It becomes the story's body (HTML, sanitised again by Stories.parts), so the story's page
  # shows the whole story (Stories.from_collection: full_text).
  module StoryTexts
    PATH = Rails.root.join("data/record-story-texts.jsonl")
    NOTES = "Notes"

    Text = Data.define(:author, :html)

    # { url => Text } from the file; none when it is missing or unreadable (the stories then link to where they were published)
    def self.load(path = PATH)
      File.foreach(path).filter_map do |line|
        entry = JSON.parse(line)
        [ entry["url"].to_s, Text.new(author: entry["author"].to_s.presence, html: html(entry["text"].to_s)) ] if entry["text"].present?
      end.to_h
    rescue StandardError => e
      Rails.logger.warn("CollectionStories::StoryTexts: #{path} not read (#{e.class}: #{e.message})") unless e.is_a?(Errno::ENOENT)
      {}
    end

    # The text as HTML: every word escaped, then the structure's markup
    def self.html(text)
      blocks = text.strip.split(/\n\s*\n/).map(&:strip).reject(&:empty?)
      notes = blocks.index { |block| block.lines.first.strip == "## #{NOTES}" }
      body = notes ? blocks[0...notes] : blocks
      out = blocks_html(body)
      out << notes_html(blocks[notes..].join("\n").lines.drop(1)) if notes
      out.join
    end

    def self.blocks_html(blocks)
      blocks.chunk_while { |a, b| a.start_with?("> ") && b.start_with?("> ") }.map do |group|
        if group.first.start_with?("> ")
          "<blockquote>#{group.map { |block| "<p>#{inline(block.gsub(/^> ?/, ''))}</p>" }.join}</blockquote>"
        elsif group.first.start_with?("- ")
          "<ul>#{group.first.split(/\n(?=- )/).map { |item| "<li>#{inline(item.delete_prefix('- '))}</li>" }.join}</ul>"
        elsif group.first.start_with?("## ")
          "<h2>#{inline(group.first.delete_prefix('## '))}</h2>"
        else
          "<p>#{inline(group.first)}</p>"
        end
      end
    end

    def self.notes_html(lines)
      items = lines.map(&:strip).reject(&:empty?).map { |line| "<li>#{inline(line.sub(/\A\d+\.\s*/, ''))}</li>" }
      "<h2>#{NOTES}</h2><ol>#{items.join}</ol>"
    end

    # One paragraph's words: its lines joined, escaped, and its note marks as [N]
    def self.inline(text)
      ERB::Util.html_escape(text.split.join(" ")).to_str.gsub(/\^(\d+)/, '[\1]')
    end
    private_class_method :blocks_html, :notes_html, :inline
  end
end
