# Plan: a better Stories page and better recommendations on the record page (/2027)

Asked for by Dean Noble (product owner), 8 Dec 2026: "plan to improve the stories index page and the recommended sections on the
record page". This plan was for his review; he asked Claude to decide its questions (decision 27), and it is now being carried out. It builds on what is live (#151, the Stories page) and on the
two open pull requests from the record-page session, which must merge first: #153 (Stories from our collection on a grey band, text
cards; Related records only with pictures; layout by card count) and #154 (the record-story map's stories read here in full).

Evidence: the live Stories page and #153's record page looked at on 8 Dec 2026 (1440px and 375px), a design review (hierarchy,
type, spacing, colour, states, accessibility, responsiveness, content), and the museum sites looked at on 7 Dec 2026 (British Museum,
V&A, the Met, National Gallery of Art, Rijksmuseum, Museums Victoria, Te Papa, National Museum of Australia, Art UK, Science Museum).

## What is wrong today

### The Stories page (`/browse/stories`)

| # | Severity | What | Why it matters |
|---|---|---|---|
| S1 | Important | The three themes at the foot are public placeholders: "Twentieth-century prints (placeholder)" and two more. | They read as unfinished to every visitor. |
| S2 | Important | Page 1 is mostly bare cards. 6 of its 12 cards are "From the Collection [month]", and 8 of 12 have no summary. 62 of 93 stories (the magazine and blog stories from the record-story map) have only a title. | A title such as "From the Collection May 2019" gives no reason to open it. The cards don't say what a story is about. |
| S3 | Important | 82 of 93 stories have no date, so after the dated Grainger stories the list is A–Z, not newest first. | Visitors can't tell recent stories from old ones, and the order looks random. |
| S4 | Important | The grid is ragged: picture cards (about 360px tall) sit beside text cards (about 90px). | The eye has no steady line to scan, and the text cards look like missing content. |
| S5 | Important | The featured story has no picture: its own picture belongs to a record that may not be shown, so the feature falls back to a text card. | The page's most prominent slot has the least to see. |
| S6 | Polish | A 288px navy hero with no picture, then a "Jump to" bar, then the tools: the first story starts at 706px (desktop) and 832px (phone). | Content starts late, and on a phone it's below the first screen. |
| S7 | Polish | The card kicker names only the site ("Grainger Museum"), never the kind (article, blog post, magazine article) or the reading time. | Te Papa, the Met and the NGA show both; visitors use them to choose. |
| S8 | Polish | "University of Melbourne Collections magazine" is 45 characters long in a filter chip. | It makes the chip row wrap. "Collections magazine" says the same. |

### The record page's recommended sections (with #153)

| # | Severity | What | Why it matters |
|---|---|---|---|
| R1 | Important | Story cards say "Article · University of Melbourne Collections magazine" and nothing about this object. On "Despair" all three cards look the same. | A visitor can't tell why a story is here, or which one to read. The map already holds the sentence that names the object (its `excerpt` column), but nothing uses it. |
| R2 | Important | Related records give no reason. Solr's More Like This picks them, and the cards repeat "Work · University Art Collection". | "Related" without a reason reads as random. Backlog ticket CCS-39 (understand why something matched) asks for this kind of explanation. |
| R3 | Polish | Neither section leads anywhere when there are more than four. | The Met, V&A and Art UK give a "see all" route. Here the fifth story or record is lost. |
| R4 | Polish | The headings speak in two voices: "Stories from our collection" (first person, with a description line) and "Related records" (no description). | Small, but the two sections should read as a pair. |

What works and should stay:
- one stories section, with the stories above Related records;
- text cards on the grey band, which keep pictures for the records;
- the layout by card count (1 to 4);
- Blacklight's page links and the header search on the Stories page;
- labelled search and filters with `aria-current`;
- 44px targets and colour tokens throughout;
- the stories opening on this site, in full (#154).

## The plan

Five pieces of work, in order. Each is one pull request, built test first. Each passes the University's accessibility build-and-audit
and is checked in a browser at 1440px and 390px before it merges.

### 1. Every story says what it is about (S2, S7, R1)

Design:
- **Card standfirst.** A card shows a standfirst under the title: the story's summary, or else its first sentence or two (up to about
  160 characters) from the text #154 brings in.
- **Card kicker.** The kicker gives the kind and the site, plus the reading time when the full text is here: "Magazine article ·
  Collections magazine · 4 min read".
- **Record-page story cards.** These also quote the sentence that names this record, as a short excerpt in quotation marks. For
  example: "… Bernard Hall, Despair, 1952, oil on canvas …". This is the "why is it here" line.

Engineering:
- `Stories::Story#standfirst` and `#kind` live next to `#reading_minutes`, so one place decides what a card says.
- `CollectionStories::RecordStoryMap` keeps each (record, story) pair's excerpt. `CollectionStories#for(document)` returns stories that
  can give `excerpt_for(document.id)`.
- The excerpt is cut to whole words, and the record's own words stay intact.
- Tests: the model gets a test for each rule (a summary wins; the first sentence when there's none; an excerpt only for the record it
  names). The record-page and Stories-page integration tests check the rendered text.

Accessibility: the excerpt is a `<blockquote>`, or text in quotation marks, inside the card. It is not part of the link name, so the
link still reads as the story's title (WCAG 2.4.4).

### 2. One story card everywhere, the same height in a row (S4, S5, S6, S8)

Design:
- **One card.** The Stories page, "You may also like" and the record page all use the same card.
- **Layout.** A picture card keeps its 3:2 frame. A text card has the same structure, with a coloured top rule and its standfirst
  where the picture would be. Cards in a row line up (CSS grid with `grid-auto-rows`, stretched cards).
- **The feature** is the newest story whose picture may actually be shown (the record's access and sensitivity rules are checked
  before it is chosen), so it's never a text card.
- **The hero** shrinks to its title and intro when there's no picture (about 160px). The "Jump to" bar goes, since the tools and
  sections sit right under it. On a phone the first story then starts on the first screen.
- **Short site names** in the chips and kickers ("Collections magazine"). The full name stays on the story page.

Engineering:
- A `NexusCcs::StoryCardComponent` (ViewComponent, with `layout: :feature | :grid | :compact`) replaces `stories/_card.html.erb` and
  `CollectionStoryComponent`. This deletes one of the two card systems, so a change to how a story card looks happens in one place.
- Done (8 Dec 2026), changed: the two cards were **not merged**. The record page's card is deliberately the search results' card
  (#153: it looks like every other card on the site), and the Stories page's is a picture card that also draws themes, so one
  component would only hold both templates behind a switch. What was really duplicated was what a story card *says* (its kind,
  date and month rule), worked out separately in `stories/index` and `stories/show`, which had drifted: "You may also like" still
  gave the long site name. `NexusCcs::StoryCardComponent` replaces the `stories/_card` partial, and its `for_story` and `for_theme`
  are now the one place that decides this, so "You may also like" shows the short name too.
- `Stories::Listing` takes the picture rule as a dependency (`picture: ->(story) { … }`), so it can choose a feature that will really
  show a picture. In the page this is the tiles helper's rule; in tests it's a lambda. That gives two adapters, so the seam is real.
- Tests: component tests for each layout and for a story with and without a picture, a Listing test for the feature rule, and the
  system tests' phone check (no sideways scroll) and axe check on both pages.

### 3. Dates and order that mean something (S3)

Design:
- **Every story gets a date.** Blog posts take theirs from their address (`/2016/05/19/`). Magazine articles take their issue's date
  ("Issue 6, June 2010"). Museums Victoria articles take theirs from the API's `yearWritten`. The Grainger stories keep their month.
- **Sort.** The Stories page gets "Sort: Newest first | A–Z", newest first by default, next to the search box.

Engineering:
- **Dates come from the source, upstream.** The 2026 repository's `map_records_to_stories.py` and `fetch_stories.py` add a
  `story_date` column. The URL inventory already gives each magazine issue's date ("Issue 25, December 2019"). The CSV is copied
  here as before.
- **In this app.** `RecordStoryMap` reads `story_date`, and `Stories::Listing` takes `sort:`.
- **Tests.**
  - The mapper's Python tests check the date for a blog address, a magazine issue and a Museums Victoria article.
  - The Listing tests check both sort orders.
  - An integration test checks that the sort control keeps the query and the site.

### 4. Related records that say why (R2, R4)

**Needs Dean's decision first.** Decision 19 removed "Similar objects" and its labelled rows. This piece keeps one Related records
section, so it is not those rows back, but it does add a reason line.

Design:
- **One reason line per card**, from the strongest field the related record shares with this record: "Same maker: Bernard Hall", "Same
  named collection: Ewing Collection", "Same subject: portraits", "Same object type: etching".
- **No reason, no line.** When none of these fields match, the card shows no reason. It never makes one up.
- **A description line under the heading,** in the same voice as the stories': "Records like this one, chosen by what they share with
  it."

Engineering:
- `RelatedRecords::Reason.for(record, related)` is a pure module, with no Solr: it compares the fields and returns a label and value,
  or nil. It is deep (field order, display names, people's names, case and punctuation are all hidden behind one call) and tested on
  its own.
- `RelatedRecordsComponent` asks it for each card. More Like This is unchanged.

### 5. A way on from four (R3)

Design:
- **Stories.** With more than four stories, the stories section ends with "All N stories about this record". This opens the
  Stories page narrowed to this record (`/browse/stories?record=<id>`).
- **Related records.** That section ends with "More by [maker]", a catalogue search filtered to the maker, when the record has a maker.

Engineering:
- `Stories::Listing` takes `record:`, which keeps the stories whose records include it. The results page shows it as a pill-like line,
  "Stories about: Despair", with a way to clear it.
- The "More by" link is an ordinary Blacklight facet search (`f[creator_ssim][]=…`), so it needs no new route.

Done (8 Dec 2026), with one change. "All N stories about this record" was **not built**: no record has more than three stories (304 records
have one, 37 have two, 10 have three), and the section already shows four, so the link would never appear. It can come back if the map
grows past four for a record. "More by [maker]" is built as `RelatedRecords::MoreBy`. It uses the first specific maker ("Unknown" is
none), and only appears when the index holds more than this one record by them, so it never opens just the record the visitor is on.
The link has no number, and opens every record by the maker, with or without a picture, as the browse menus do.

### Also: placeholders (S1)

The Stories page hides themes whose title is still marked "(placeholder)" until the collections team approves their wording. The theme
pages still work at their addresses for review. This is one line in `StoriesController#index` and one test. **Dean to confirm**, because
decision 13 chose to show placeholder wording, marked, on purpose.

## Order, ownership and what each needs

| # | Piece | Waits for | Touches | Who |
|---|---|---|---|---|
| 1 | What a story is about | #153, #154 merged | stories models, the record-story map, card views | one session |
| 2 | One card | 1 | the card component, stories page, record page stories section, stories.css, collection_stories.css | same session (it replaces #153's card) |
| 3 | Dates and order | the 2026 mapper change | the 2026 mapper, then `RecordStoryMap` and `Listing` | can run alongside 1 and 2 (different files until the CSV copy) |
| 4 | Related reasons | **Dean's decision**, #153 | `RelatedRecordsComponent`, a new `RelatedRecords::Reason` | separate, small |
| 5 | A way on | 1 and 2 | `Listing`, the stories section, the related section | last |
| S1 | Placeholders | **Dean's decision** | `StoriesController`, one test | anyone, tiny |

Every piece follows the house rules: test first, the University accessibility build and audit, Blacklight's own components where they
exist, the browser checked at 1440px and 390px, a decision row for any visible change, and a PR merged by the agent once CI passes.

## Decided (8 Dec 2026)

Dean asked Claude to make these decisions (decision 27). Related records get one reason line each. Placeholder themes are left
off the Stories page until their wording is approved. Every story stays on the Stories page, since all now have their full text.
The Grainger Museum's home page becomes a starting page for the map. The plan is being carried out in the order above.

## The questions that were asked

1. **Related records:** may they show one "Same maker / Same collection / …" reason line each (piece 4)? This revisits decision 19's
   removal of the labelled rows, though it keeps one section.
2. **Placeholder themes:** hide them on the Stories page until the wording is approved?
3. **Bare magazine and blog stories:** keep them on the Stories page now that each card will have a standfirst from its full text
   (piece 1), or list only the illustrated stories?
