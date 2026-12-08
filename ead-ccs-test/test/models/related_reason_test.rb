# frozen_string_literal: true

require "test_helper"

# Why a related record is related (RelatedRecords::Reason, decision 27): the strongest field it shares with the record, as a short
# line on its card ("Same maker: Bernard Hall"); nothing when the two share none of these fields. No reason is ever invented.
class RelatedReasonTest < ActiveSupport::TestCase
  def doc(fields) = SolrDocument.new({ "id" => "x" }.merge(fields))

  def reason(record, related) = RelatedRecords::Reason.for(doc(record), doc(related))&.to_s

  test "the same maker is the strongest reason, named as a person reads it" do
    assert_equal "Same maker: Bernard Hall",
                 reason({ "creator_ssim" => [ "Hall, Bernard" ], "subject_ssim" => [ "despair" ] },
                        { "creator_ssim" => [ "Hall, Bernard" ], "subject_ssim" => [ "despair" ] })
  end

  test "then the same named collection, then the same subject" do
    assert_equal "Same named collection: Ewing Collection",
                 reason({ "creator_ssim" => [ "Hall, Bernard" ], "named_collection_ssim" => [ "Ewing Collection" ] },
                        { "creator_ssim" => [ "Young, Blamire" ], "named_collection_ssim" => [ "Ewing Collection" ] })
    assert_equal "Same subject: Portraits",
                 reason({ "subject_ssim" => [ "Portraits", "Melbourne" ] }, { "subject_ssim" => [ "portraits" ] })
  end

  test "then the most specific kind of object they share, never a general one" do
    assert_equal "Same kind of object: etchings",
                 reason({ "classification_ssim" => [ "Art and design", "prints", "etchings" ] },
                        { "classification_ssim" => [ "Art and design", "prints", "etchings" ] })
    assert_nil reason({ "classification_ssim" => [ "Art and design", "Work" ] }, { "classification_ssim" => [ "Art and design", "Work" ] })
  end

  test "an unknown maker is no reason, and records that share nothing get no line" do
    assert_nil reason({ "creator_ssim" => [ "Unknown" ] }, { "creator_ssim" => [ "Unknown" ] })
    assert_nil reason({ "creator_ssim" => [ "Hall, Bernard" ] }, { "creator_ssim" => [ "Young, Blamire" ] })
  end
end
