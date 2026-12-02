require "test_helper"

class ZeroResultsTest < ActiveSupport::TestCase
  test "filtered? is true for any filter, false for a search alone" do
    assert ZeroResults.filtered?({ "q" => "skull", "f" => { "has_digital_asset" => [ "with" ] } })
    assert ZeroResults.filtered?({ "q" => "skull", "range" => { "date_range" => { "begin" => "1900" } } })
    assert_not ZeroResults.filtered?({ "q" => "skull", "any_assets" => "1" })
  end
end
