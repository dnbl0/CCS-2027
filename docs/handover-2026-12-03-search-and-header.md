# Handover: /2027 search banner, header and record page (3 Dec 2026)

Everything below is on **dnbl0/CCS-2027 PR #130** (branch `design/browse-menu-collections`, worktree
`/Users/nobled/CCS-2027-worktrees/browse-menu`). **Not merged.** Dean asked to test it locally before merging (the Azure site was off,
weekdays 9-6). Merge it yourself once Dean says it looks right and both CI checks pass (`rails`, `system`).

## Merged and live earlier today (for context)
- #127 home: Art Collection as one tile, tiles open the filtered search, sections after Explore removed.
- #128 record page: no "More by this creator" / "From the same place", no Zoom and pan viewer.
- #129 backlog-only scope: everything no Jira ticket covers removed (decision 19 in `docs/decisions-2027.md`; full old site on tag
  `archive-2027-before-backlog-scope`; restore guide `docs/removed-features-2027.md`).

## What PR #130 contains
1. **Header:** Search collections is the University mega menu (four columns filled column-first, full width beside the logo) of the home
   page's collections (`HomeCollections`), each opening what its home tile opens. The header asks Solr nothing (`Categories.kept_values`).
   **The Browse menu item is removed** (Dean).
2. **Record page:** the partly-withheld card is a tooltip (button "N more digital assets are not shown" + popover with the notice and
   request link), styled after unimelb.edu.au's header login popover (`uom-login-menu__popover`); reuses `help_tip_controller.js`
   (+ `clickAway`). WCAG 2.2 AA browser test at 1440/390/320. Every image is a thumbnail; the one on show is `aria-pressed` with a cyan
   frame.
3. **Search banner** (Figma `SPCgERnZ1Mh4MTkeZJtEhC` node 263:5579): navy, "Search the collection", "1–40 search results for **TERM**".
   **Search terms are removable tags** in every bar that searches the records (banner, home hero, sticky strip, phone menu):
   `SearchTerms` (split/join on top-level OR), `SearchTermTagsComponent`, `TermsSearchBarComponent` (Suggesting… extends it).
   Typing more words beside tags **broadens** (joined with OR) via `CatalogController#combine_search_terms` (form sends `terms[]` + `q`,
   redirects to one `q`). Tags wrap (never cut off); the sticky strip scrolls them and hides them below 576px.
4. **Filter line** (`#appliedParams`) follows Blacklight's demo: "N results", "Your selections:", one pill per value showing filter name
   + Blacklight's separator + value, **Start over** -> `/catalog?f[has_digital_asset][]=with&search_field=all_fields`. No query pill (the
   tags replace it). It sits in a **full-width band between the banner and the results** (`.applied-params-band`, rendered from
   `SearchBannerComponent`). **No max-width** on `.search-banner__inner` or the band (Dean changed his mind from 1240px).
5. **Collection intro removed** (`CollectionIntroComponent` deleted).

## Open / next
- **CI on the latest commit (`ba23edd2`)**: `rails` passed; `system` was still running at handover. Earlier runs flaked on Turbo-reload
  timing tests (`digital_asset_switch`, `dynamic_filters`) - re-run the job once before treating them as real. Watch especially
  `sticky_search_test.rb:125` (suggestions in the sticky bar): it failed before the popup positioning fix
  (`.search-terms-field > auto-complete { position: relative }`); unconfirmed since.
- Ask Dean: (a) should new words **narrow** (AND) instead of broaden (OR)? one line in `SearchTerms.add`; (b) two values of the same
  filter match **all** (existing behaviour) - should they match any?; (c) the Browse page still exists at /browse (only the menu item
  went) - keep?
- Dead CSS from removed entity pages is still in `home_sections.css`, and `explore.*` locale keys are unused: both left for after
  ccs-2027-03's PR #126 (it edits those files). Tell ccs-2027-03 when #130 merges so it rebases.
- Local preview: `cd /Users/nobled/CCS-2027-worktrees/browse-menu/ead-ccs-test && DB_SUFFIX=_homecoll SAVED_RECORDS=on
  SOLR_URL=http://127.0.0.1:8985/solr/blacklight-core bin/rails s -p 3111` -> http://127.0.0.1:3111/ (stops when the session ends).
  Use `DB_SUFFIX` - the default dev database is shared with other worktrees.
- Many system tests need the CI index and fail locally the same way on main (sticky, search_journeys); judge them in CI.
