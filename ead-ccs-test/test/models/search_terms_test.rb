# frozen_string_literal: true

require "test_helper"

# A query's terms (SearchTerms): what the search banner shows as removable tags, and how a tag's removal and new words change the query
class SearchTermsTest < ActiveSupport::TestCase
  test "a plain query is one term, kept as typed" do
    assert_equal [ "art deco" ], SearchTerms.split("art deco")
    assert_equal [], SearchTerms.split("  ")
    assert_equal [], SearchTerms.split(nil)
  end

  test "terms are the query's top-level OR parts; an OR inside quotes or parentheses stays in its term" do
    assert_equal [ "art deco", "bauhaus" ], SearchTerms.split("(art deco) OR bauhaus")
    assert_equal [ %("black OR white"), "photo" ], SearchTerms.split(%("black OR white" OR photo))
    assert_equal [ "cat OR dog AND bird", "fish" ], SearchTerms.split("(cat OR dog AND bird) OR fish")
    assert_equal [ "lower or case" ], SearchTerms.split("lower or case"), "only the capital OR joins terms (CCS-34)"
  end

  test "joining wraps a term of several words in parentheses only when there is more than one term" do
    assert_equal "art deco", SearchTerms.join([ "art deco" ])
    assert_equal "(art deco) OR bauhaus", SearchTerms.join([ "art deco", "bauhaus" ])
    assert_equal %("art deco" OR bauhaus), SearchTerms.join([ %("art deco"), "bauhaus" ])
    assert_equal "", SearchTerms.join([])
  end

  test "new words broaden the search: they are another term, joined with OR" do
    assert_equal "(art deco) OR bauhaus", SearchTerms.add([ "art deco" ], "bauhaus")
    assert_equal "art deco", SearchTerms.add([ "art deco" ], "  ")
    assert_equal "bauhaus", SearchTerms.add([], "bauhaus")
    assert_equal "art OR bauhaus", SearchTerms.add([ "art", "bauhaus" ], "bauhaus"), "a term already there is not added twice"
  end

  test "removing a term leaves the others, and removing the last leaves an empty query" do
    assert_equal "bauhaus", SearchTerms.without("(art deco) OR bauhaus", 0)
    assert_equal "art deco", SearchTerms.without("(art deco) OR bauhaus", 1)
    assert_equal "", SearchTerms.without("art", 0)
  end
end
