# frozen_string_literal: true

require "test_helper"

# A story card's standfirst when the story has no summary of its own (Standfirst): its first sentence or two, to about 160
# characters, cut at a word with an ellipsis when the first sentence is longer.
class StandfirstTest < ActiveSupport::TestCase
  test "the first sentences that fit" do
    text = "Joseph Brown gave 75 works to the University. He was a generous donor. His gift changed the collection for good, " \
           "and it is still shown today in many exhibitions across the campus."
    assert_equal "Joseph Brown gave 75 works to the University. He was a generous donor.", Standfirst.from(text)
  end

  test "a first sentence too long is cut at a word, with an ellipsis" do
    text = "In 1950 the collection of the Grainger Museum held #{'many fine instruments and letters ' * 8}from his travels."
    result = Standfirst.from(text)
    assert_operator result.length, :<=, 161
    assert result.end_with?("…")
    assert_no_match(/\s…\z/, result)
  end

  test "space and line breaks are tidied, and no text gives nothing" do
    assert_equal "A short story.", Standfirst.from("  A short\n  story.  ")
    assert_nil Standfirst.from("")
    assert_nil Standfirst.from(nil)
  end
end
