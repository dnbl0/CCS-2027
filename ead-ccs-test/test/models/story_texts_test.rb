# frozen_string_literal: true

require "test_helper"
require "csv"

# The full text of the record-story map's stories (data/record-story-texts.jsonl), read on this site (the University and other
# publishers gave permission, Dean, 7 Dec 2026). Each text is the article's own words with its structure restored: paragraphs
# split by blank lines, "## " headings, "> " block quotations, "^N" note marks and a "## Notes" list of "N. text" lines.
class StoryTextsTest < ActiveSupport::TestCase
  TEXT = <<~TEXT
    A portrait of significance by John Longstaff (pictured right).^1 Painted in 1922,
    this portrait features a dark palette.

    ## The collection

    > I have tried in this Museum to trace the indebtedness of composers.

    Ewing acquired the works over 30 years.^2

    ## Notes
    1. Peter Smith, Longstaff, 1999, p. 12.
    2. Ewing papers, University of Melbourne Archives.
  TEXT

  def texts_file(*lines)
    file = Tempfile.new([ "record-story-texts", ".jsonl" ])
    lines.each { |line| file.puts(line.to_json) }
    file.close
    file.path
  end

  test "paragraphs, headings, block quotations and note marks become the story page's HTML" do
    html = CollectionStories::StoryTexts.html(TEXT)

    assert_includes html, "<p>A portrait of significance by John Longstaff (pictured right).[1] Painted in 1922, this portrait features a dark palette.</p>"
    assert_includes html, "<h2>The collection</h2>"
    assert_includes html, "<blockquote><p>I have tried in this Museum to trace the indebtedness of composers.</p></blockquote>"
    assert_includes html, "<p>Ewing acquired the works over 30 years.[2]</p>"
  end

  test "the notes are a numbered list under a Notes heading" do
    html = CollectionStories::StoryTexts.html(TEXT)

    assert_includes html, "<h2>Notes</h2><ol><li>Peter Smith, Longstaff, 1999, p. 12.</li><li>Ewing papers, University of Melbourne Archives.</li></ol>"
  end

  test "a list set out in the source is a list: a paragraph of '- ' lines" do
    html = CollectionStories::StoryTexts.html("Donations from Dr Joseph Brown:\n\n- Sidney Nolan, Bush verandah no. 1, 1948\n- Sidney Nolan, Bush verandah no. 2, 1948")

    assert_equal "<p>Donations from Dr Joseph Brown:</p><ul><li>Sidney Nolan, Bush verandah no. 1, 1948</li><li>Sidney Nolan, Bush verandah no. 2, 1948</li></ul>", html
  end

  test "the text is text: markup in it is escaped, never run" do
    html = CollectionStories::StoryTexts.html("A <script>alert(1)</script> & co.")

    assert_equal "<p>A &lt;script&gt;alert(1)&lt;/script&gt; &amp; co.</p>", html
  end

  # The data files themselves: every article or blog post the map shows is read here in full
  test "every story in the record-story map has its full text" do
    shown = CSV.read(CollectionStories::RecordStoryMap::PATH, headers: true)
               .select { |row| CollectionStories::RecordStoryMap::TYPES.include?(row["story_type"]) }.map { |row| row["story_url"] }.uniq
    texts = CollectionStories::StoryTexts.load

    assert_empty shown - texts.keys, "stories in data/record-story-map.csv with no text in data/record-story-texts.jsonl"
  end

  test "the texts are read from their file by story address, with the author; none when there is no file" do
    path = texts_file({ "url" => "https://m.example/ewing.pdf", "author" => "Cathleen Rosier", "text" => TEXT })

    found = CollectionStories::StoryTexts.load(path)
    assert_equal [ "https://m.example/ewing.pdf" ], found.keys
    assert_equal "Cathleen Rosier", found["https://m.example/ewing.pdf"].author
    assert_includes found["https://m.example/ewing.pdf"].html, "<h2>Notes</h2>"
    assert_empty CollectionStories::StoryTexts.load("/no/such/file.jsonl")
  end
end
