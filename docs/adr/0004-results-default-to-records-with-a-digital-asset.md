# Results default to records with a digital asset

A search shows records that have a digital asset unless the visitor chooses otherwise (introduced in commit 7d5b7fc,
October 2026). The filter is applied by a redirect (`SearchDefaults`, called from `CatalogController`) and shown as a
removable pill; removing it adds an `any_assets` marker that travels on every link of that search. Advanced search does not
apply the default: the visitor sets Digital asset on its form.

## Update, 1 December 2026: a switch, not a filter

As on CCS-Static (stakeholder feedback, 1 Dec 2026), the choice is an on/off switch, "With a digital asset", at the top of the
results before sort (`NexusCcs::DigitalAssetSwitchComponent`, rules in `DigitalAssetSwitch`). It is not a pill or a sidebar
filter on the results page and is not counted in "Search filters (n)"; "Clear filters" leaves it as it was, like sort and per
page. The address is unchanged (on: `f[has_digital_asset][]=with`; off: `any_assets=1`), so saved links still work. A search
that finds nothing has no toolbar, so there the choice stays a pill in its Filters row. Advanced search still offers it.

## Consequences

Any link or test that wants every record must carry `any_assets`. The rules live in one module, `SearchDefaults`, which is
tested directly (`test/models/search_defaults_test.rb`).
