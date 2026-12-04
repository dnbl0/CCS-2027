# Features removed from /2027 (3 Dec 2026), and how to bring them back

Dean (the owner) asked that the /2027 site not go beyond what is approved in the Jira backlog (board 7044, label CCS-2027, with the
2026 labels CCS-2026 and MVP for the core), and that what is removed be kept so it can be added back
([decision 19](decisions-2027.md)). The backlog was read on 3 Dec 2026: 90 tickets carry CCS-2027.

## Where the removed features are kept

- **Tag `archive-2027-before-backlog-scope`** and **branch `archive/2027-features-outside-backlog`** (both commit `a87d8547`): the whole
  site as it was, every feature below working, with its tests. Nothing is lost.
- **`ead-ccs-test/docs/removed/`**: the design documents of the removed features (browse hubs and entity pages; colour and Looks
  similar). `ead-ccs-test/docs/time-and-place.md` stays in place, as the Place filter it also describes stays.

## What was removed

| Feature | Approved before as | Pull request |
|---|---|---|
| More by this creator, From the same place (the labelled rows under a record) | the Similar fragment (decision 8) | dnbl0/CCS-2027#128 |
| The record page's Zoom and pan (OpenSeadragon, IIIF tiles) | CCS-57 viewer (Dean asked for it off the record page) | dnbl0/CCS-2027#128 |
| Home page sections after Explore the collections (ways in, Classifications, Look closer, Places, Time, On this day, Recently viewed); the Art Collection's twelve tiles | the homepage redesign | dnbl0/CCS-2027#127 |
| Browse by object type, classification, material, place, time, maker, subject, colour (their pages and Browse sections) | decisions 8, 13 | this change |
| Entity pages: a maker's, place's, subject's, century's or decade's own page | decision 8 | this change |
| Explore by time (timeline) and by place (map, Leaflet) | decision 14 | this change |
| Browse by colour, the Colour filter, Looks similar, the colour extraction tasks (`colour:*`) | decision 15 | this change |
| Similar objects on the record page (related records are back since 4 Dec 2026 as Blacklight's More Like This, decision 21) | decision 8 | this change |
| Record and gallery embeds (`/embed/*`), oEmbed, the embed code in the Share dialog | decision 8 | this change |

Kept, each under its ticket: browse by collection and named collection, and the collection pages (CCS-19); Stories, Themes and Discover
with Featured, Pick of the day and Trending (epic CCS-4, "themes, carousels"); the Place filter and its geocoding (CCS-212); lists,
sharing by link and galleries (CCS-46, 61, 129); the IIIF manifest (CCS-57); the de-bias notices and their page
(CCS-21).

## Removed later

| Feature | Ticket | Decision | Kept on | Pull request |
|---|---|---|---|---|
| Compare images side by side: `/compare`, Compare images and Add to compare on the record page, the Compare link in the Saved menu, OpenSeadragon | CCS-58 (still in the backlog; the owner said on 4 Dec 2026 it is no longer required) | [22](decisions-2027.md) | tag `archive-2027-before-compare-removal` | this change |

To bring Compare back, take its files from that tag (`app/controllers/compare_controller.rb`, `app/views/compare`,
`app/models/compare_list.rb`, `app/components/nexus_ccs/compare_actions_component.*`, `app/javascript/controllers/compare_controller.js`
and `deep_zoom_viewer.js`, `vendor/javascript/openseadragon.js`, `app/assets/stylesheets/components/media_viewer.css`,
`config/locales/compare.en.yml`, `test/integration/compare_test.rb`), the `openseadragon` gem and its importmap pins, the routes, the
record actions and Saved menu entries, the strings in `site_text.en.yml` and the Compare section of `ead-ccs-test/docs/media-viewer.md`.
Keep the rules that moved to `digital_assets.css`.

## Bringing one back

Every removal is a set of whole files plus small edits, so the safest way back is to take the feature's files from the tag and re-apply
its edits, on a branch, with its tests:

```
git fetch origin --tags
git switch -c restore/<feature> origin/main
git diff a87d8547 origin/main --stat -- ead-ccs-test        # what changed since the archive
git checkout archive-2027-before-backlog-scope -- <the feature's files>   # e.g. app/controllers/explore_controller.rb app/views/explore
```

Then put back its route (config/routes.rb), its entry points (BrowseHubs::HUBS, CategoriesHelper::BROWSE_SECTIONS, the record page)
and its tests from the tag, run `bin/rails test`, and record the owner's approval as a new row in [decisions-2027.md](decisions-2027.md).
Ask the agent that does it to read this table and the tag's version of the feature's design document first.
