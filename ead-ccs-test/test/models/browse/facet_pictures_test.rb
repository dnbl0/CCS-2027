require "test_helper"

class Browse::FacetPicturesTest < ActiveSupport::TestCase
  def doc(id, year: nil, **fields)
    { "id" => id, "src" => "/#{id}.jpg", "year" => year, **Browse::FacetPictures::VALUE_FIELDS.to_h { |field| [ field, Array(fields[field.to_sym]) ] } }
  end

  test "each value takes the first record that carries it, any of its spellings, and no picture twice" do
    pictures = Browse::FacetPictures.new([ doc("a", object_type_ssim: "Painting", creator_ssim: "Bunny, Rupert"), doc("b", object_type_ssim: "Painting"),
                                           doc("c", creator_ssim: "Bunny, R.") ])

    assert_equal "a", pictures.value("object_type_ssim", "Painting").id
    assert_equal "c", pictures.value("creator_ssim", "Bunny, Rupert", "Bunny, R.").id, "a is taken: the next record with either spelling"
    assert_nil pictures.value("subject_ssim", "Travel")
  end

  test "the records the page already shows are taken last" do
    pictures = Browse::FacetPictures.new([ doc("a", object_type_ssim: "Print"), doc("b", object_type_ssim: "Print") ], [ "a" ])
    assert_equal "b", pictures.value("object_type_ssim", "Print").id
    assert_equal "a", pictures.value("object_type_ssim", "Print").id, "nothing else carries it: the shown one after all"
  end

  test "a value none of the page's records carries takes a picture of its records anywhere, found in one request for the page's values" do
    pictures = Browse::FacetPictures.new([ doc("a", subject_ssim: "Travel") ])
    asked = []
    pictures.define_singleton_method(:elsewhere) do |queries|
      asked << queries
      queries.to_h { |query| [ query, query.include?("London") ? [ { "id" => "far", "src" => "/far.jpg" } ] : [] ] }
    end

    pictures.prepare([ [ "subject_ssim", [ "Travel" ] ], [ "subject_ssim", [ "England, London" ] ], [ "subject_ssim", [ "Nowhere" ] ] ])

    assert_equal 1, asked.size
    assert_equal 3, asked.first.size, "every value, in the one request"
    assert_equal "a", pictures.value("subject_ssim", "Travel").id
    assert_equal "far", pictures.value("subject_ssim", "England, London").id
    assert_nil pictures.value("subject_ssim", "Nowhere")
  end

  test "a record whose first value is the one shown is chosen before one that only mentions it (its main maker)" do
    pictures = Browse::FacetPictures.new([])
    found = [ doc("mostly-other", creator_ssim: [ "Other, A", "Ramsay, Hugh" ]), doc("mostly-ramsay", creator_ssim: [ "Ramsay, Hugh", "Other, A" ]) ]
    pictures.define_singleton_method(:elsewhere) do |queries|
      queries.to_h { |query| [ query, found ] }
    end

    pictures.prepare([ [ "creator_ssim", [ "Ramsay, Hugh" ] ] ])
    assert_equal "mostly-ramsay", pictures.value("creator_ssim", "Ramsay, Hugh").id
  end
end
