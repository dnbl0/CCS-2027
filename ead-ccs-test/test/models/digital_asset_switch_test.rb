require "test_helper"

# "With a digital asset" as an on/off switch beside sort (CCS-Static, 1 Dec 2026); the address is the same as the filter's
class DigitalAssetSwitchTest < ActiveSupport::TestCase
  ON = { "q" => "skull", "f" => { "has_digital_asset" => [ "with" ], "collection_ssim" => [ "Grainger Museum" ] }, "page" => "3" }.freeze
  OFF = { "q" => "skull", "any_assets" => "1", "page" => "2" }.freeze

  test "it is on when the filter is applied, off otherwise" do
    assert DigitalAssetSwitch.on?(ON)
    assert_not DigitalAssetSwitch.on?(OFF)
    assert_not DigitalAssetSwitch.on?({ "f" => { "has_digital_asset" => [ "without" ] } })
  end

  test "turning it off keeps the other filters, adds the marker and starts at page one" do
    assert_equal({ "q" => "skull", "f" => { "collection_ssim" => [ "Grainger Museum" ] }, "any_assets" => "1" }, DigitalAssetSwitch.off(ON))
    assert_equal({ "q" => "skull", "any_assets" => "1" }, DigitalAssetSwitch.off({ "q" => "skull", "f" => { "has_digital_asset" => [ "with" ] } }))
  end

  test "turning it on drops the marker and starts at page one" do
    assert_equal({ "q" => "skull", "f" => { "has_digital_asset" => [ "with" ] } }, DigitalAssetSwitch.on(OFF))
  end

  test "clearing the filters keeps the switch as it was, like sort and per page" do
    cleared = { "q" => "skull", "sort" => "date-desc" }
    assert_equal cleared.merge("f" => { "has_digital_asset" => [ "with" ] }), DigitalAssetSwitch.keep(cleared, from: ON)
    assert_equal cleared, DigitalAssetSwitch.keep(cleared, from: OFF)
  end
end
