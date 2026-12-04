# Compliance register (CCS-148, BR-18.04)

Jira CCS-148: *"As the Nexus CCS, I want to comply with copyright law, rights-based access policies, and Indigenous data governance requirements so that all content is handled legally, ethically, and in alignment with cultural protocols."* The story has no acceptance criteria, so this register is the audit of what the application does today, what it cannot decide, and who has to decide it.

**This document is not legal advice and does not state what the law requires.** Where wording or a legal position is needed, the app carries clearly marked placeholder text for the University to approve (listed at the end). Last audited: 3 November 2026, on branch `nfr/compliance-ccs-148`.

## Summary for a non-technical reader

**What the site does now.**

- Every record page has a Copyright and use section. It shows the licence, the rights note and the credit line from the catalogue record, or says plainly that none is recorded. (Before this work, a record with none had no card at all, which could read as "no restriction".)
- Each record's digital file is handled by one of three rules, set from its licence: open (view and download), view-only (view, ask to download) or on request (not shown, ask to see). The rules are in one place (`AccessPolicy`) and are unchanged by this work. A request form collects a name, email and reason; staff act on the requests outside the site.
- Records marked Indigenous Cultural and Intellectual Property (ICIP) or Community Restricted are on request. Records noted as sensitive ask the visitor before showing their images. Records marked ICIP, Community Restricted or noted as culturally sensitive now also carry a **cultural protocols notice** that says why, and links to Help and the collection team.
- Bulk download and CSV export only ever include open records. Search engines are told not to index withheld or sensitive records, and AI crawlers are asked to keep out.
- A new **Accessibility** page (`/accessibility`) and **Privacy and data** page (`/privacy`) say what the site checks and what it stores. A new **Delete my data** page (`/my_data`, with saved records on) removes a visitor's saved records, lists, saved searches, search history and viewing choices.
- Security headers were checked. Two were added (a permissions policy and an opener policy), the form fields that hold a requester's personal details are kept out of the server logs, and every inline script now carries a CSP nonce so the content security policy can be switched from report-only to enforcing.

**What the site does not do.**

- It does not decide what the law requires, who owns what, or whether a licence is valid. It repeats what the catalogue record says.
- It does not check that the catalogue's licence, rights or ICIP fields are right or complete. About 31,000 of 40,962 records have no licence at all; the app treats them as view-only, never downloadable.
- It does not enforce the access rules on the image files themselves. The rules decide what the pages show; a file under `public/digital-assets` is served to anyone who has its address. Today only a few prototype images exist; the real digital asset system must apply the rules before real files are published.
- It has no approval screen, no staff sign-in and no email: access requests are exported by a command and actioned by people.
- It can take a record out of the public site quickly (`bin/rails "records:suppress[ID,reason]"`, CCS-112, [remove-a-record.md](remove-a-record.md)) and keeps the reason, date and who. It has no takedown request form, no record of consultation with communities, and no automatic removal of old guest data. The process, who may remove a record and the wording of the 410 page need people and policy first.
- It has not been independently audited for accessibility, privacy or security.
- It shows **the University of Melbourne's own cookie notice** (the one unimelb.edu.au uses, since 4 Dec 2026; it replaced the CCS-471 notice): a bar at the foot of the page with "Accept cookies" and "Cookie preferences" (Functional, Advertising, Personalisation). The site itself sets only essential cookies, so the categories switch nothing on or off here. The University must confirm the wording suits this site (it mentions advertising and analytics the site does not do) and decide what to do if non-essential cookies are ever added (see section 5).

**Decisions the University must make** (the full list with owners is in section 6):

1. Approve, or replace, every placeholder wording listed in section 7.
2. Say who decides what happens to an ICIP or Community Restricted record, how a community or Elder is consulted, and how fast the University answers a request or complaint.
3. Decide which licence values are open, view-only or on request (today's table is the developers' reading of the data, not a University policy), and what the 31,000 records with no licence should be.
4. Decide how long guest data, search history, access requests and server logs are kept, and who may see access requests.
5. Confirm whether the cookies need a consent banner, and whether the University's own privacy and accessibility pages are enough or this site needs its own statements (the app links to both).
6. Decide the takedown route and who can remove a record or an image (CCS-112).
7. Decide whether the site will be audited against WCAG 2.2 AA, by whom, and when.

## 1. Copyright and rights display

| Area | How the app addresses it | Evidence | Gap | Owner | Status |
|---|---|---|---|---|---|
| Licence and rights on a record page | The Copyright and use section (`NexusCcs::RecordDocumentComponent`) shows licence, rights note, credit line, a DAM caption when there is one, and responsible collection, and "About copyright and terms of use" linking to Help. With none recorded it says so (placeholder wording `nexus_ccs.rights.none_recorded`). The media viewer shows the licence chip and media metadata. | `test/integration/rights_display_test.rb` (one real record per licence value in the index, and records with none); `test/components/nexus_ccs/record_layout_test.rb`; `test/system/compliance_pages_test.rb` (axe) | The card repeats catalogue data; it cannot check it. | App (done); catalogue data: collection teams | Done in app; data open |
| Licence badges | Removed 27 Nov 2026 with the trial record pages (`/stock`, `/branded-stock`), the only pages that used `StockLicenceBadgeComponent`. The record page shows the licence as text in Copyright and use. | none | Removed |
| `licence_type` and rights vocabulary | The index holds 9 University values plus 31,111 records with none (see `AccessPolicy`). The ingest takes `rights_ssim` from EMu related rights records and `credit_line_tsim` from `ObjCreditLine`; `access_condition_ssi` from `SecRecordStatus`. | `test/models/access_policy_test.rb` | The DAM's own classification (`dAUseStatus`, release and expiry dates) is not in the index yet. Rights expiry dates are not used. | Dev team (ingest); University (vocabulary) | Gap |
| Records with no licence | Treated as view-only (never downloadable) so images are not hidden for a data gap. | `AccessPolicy` tests | 31,111 of 40,962 records. Whether "unknown" should mean viewable is a policy call. | University | Decision needed |
| Terms of use / copyright help | Help has "Copyright and terms of use" (free access, licensed, cultural conditions, contact, Copyright Office). | `help.html.erb` | Wording is the content team's, not reviewed by the Copyright Office. | University | Open |
| Credit lines and attribution on downloads | The bulk download's `manifest.csv` and the record CSV carry licence, rights, credit line and persistent link. | `test/models/bulk_download_test.rb`, `record_csv_test.rb` | The files themselves are not stamped with a credit line. | Dev team | Open |
| Structured data and AI crawlers | `StructuredData` and `llms.txt` carry the licence where known; `llms.txt` has placeholder rights wording; `noai, noimageai` is on every page. | `seo_files_test.rb`, `seo_head_test.rb` | Only honoured by crawlers that choose to. Whether AI training is allowed is a University policy. | University | Decision needed |
| Orphan works, third-party content, moral rights | Not handled by the app. | None | Needs a University position and a field to hold it. | University | Not in app |

## 2. Rights-based access

| Area | How the app addresses it | Evidence | Gap | Owner | Status |
|---|---|---|---|---|---|
| Access tiers | `AccessPolicy`: `:open`, `:view_only`, `:request`, from licence and access condition; most restrictive licence wins. | `access_policy_test.rb` | The mapping is the developers' reading of the data. Not a University policy. | University | Decision needed |
| Notice and request flow | `AccessNoticeComponent` on view-only and on-request records; `/access_requests/new` form (name, email, organisation, reason), a confirmation only the requester's browser can open, rate limit of 5 an hour. | `access_requests_test.rb`, `access_request_test.rb`, system `access_request_test.rb` | No approval screen, no sign-in, no email, no service-level time. Staff use `bin/rails access_requests:export`. Approval changes nothing in the site. | University (process); dev team (screen) | Partial |
| Bulk download | Only open records, only files held on this server, limits of 25 records, 100 files, 200 MB; a plan is shown first; sensitive records skipped unless the visitor chose to view them. | `bulk_downloads_test.rb`, `bulk_download_test.rb` | Limits are placeholders. | University | Partial |
| CSV export | Only open records (404 otherwise); cells starting `= + - @` are neutralised. | `metadata_export_test.rb`, `csv_cell_test.rb` | Metadata of withheld records is still shown on the page (by design: metadata is shown on every tier). Whether metadata for ICIP records should also be restricted is a University decision. | University | Decision needed |
| Sensitivity gate | `Sensitivity` marks records whose restriction note says "sensitive"; the visitor is asked before assets show; the choice is kept in the cookie. | `sensitivity_test.rb`, `sensitivity_choices_test.rb` | Placeholder rule until the DAM advisory flag is available. A restriction note that says "sensitive" may mean medical, cultural or other: the gate does not say which. | Dev team; collection teams | Partial |
| Enforcement on files | None: hiding is done in the pages. Files in `public/digital-assets` are served by the web server to anyone with the address. A bot guard rate-limits and blocks listed crawlers. | `bot_guard_test.rb` | A withheld file that is on the server can be fetched by its address. Needs the real DAM (signed addresses or server-checked downloads) before real withheld files are published. | Dev team | Gap, high |
| Recommendations and features | Similar records, Featured, Pick of the day and Trending never list a record whose asset is withheld (`:request`) or that is sensitive, and the cards draw no image for one. Trending counts only views of records that are open or view-only and not sensitive. | `discovery_test.rb`, `similar_records_test.rb`, `trending_records_test.rb`, `featured_records_test.rb` | A record that is withheld or marked sensitive later drops out of the sections when they next load; old counts for it are pruned after 35 days. | App | Done |
| Search engines | Withheld and sensitive records are `noindex` and left out of the sitemap; personal pages are `noindex, nofollow`. | `robots_policy_test.rb`, `sitemap_test.rb`, `personal_pages_robots_test.rb` | Search engines may already know addresses from elsewhere. | App | Done |

## 3. Indigenous data governance and cultural protocols

The relevant frameworks are named here so the University can say which it follows. The app does not claim to meet any of them.

- **ICIP**: Indigenous Cultural and Intellectual Property. The index has an `ICIP Rights` licence value on 29 records, which the app treats as on request.
- **CARE Principles for Indigenous Data Governance** (Collective benefit, Authority to control, Responsibility, Ethics).
- **AIATSIS Code of Ethics for Aboriginal and Torres Strait Islander Research**, and the AIATSIS guidance on collections.
- The University's own Indigenous strategy and protocols (Murmuk Djerring, linked from Help).

| Area | How the app addresses it | Evidence | Gap | Owner | Status |
|---|---|---|---|---|---|
| ICIP rights records | Licence `ICIP Rights` (29 records) puts the record on request; the record is `noindex`; the new cultural protocols notice says cultural protocols apply and links to Help and the collection team. | `access_policy_test.rb`; `cultural_protocols_notice_component_test.rb`; `rights_display_test.rb` | ICIP is held as a licence value. The data has no field for which community, who is the contact, or what conditions apply. The notice cannot say. | University with Indigenous advisers; dev team for fields | Partial |
| Community Restricted | `access_condition_ssi = Community Restricted` (1 record) is on request and shows the cultural protocols notice. | tests as above | As above. | University | Partial |
| Culturally sensitive images | Records whose restriction note says "culturally sensitive" get the sensitivity gate and the cultural protocols notice. | `cultural_protocols_notice_component_test.rb` | Detection is by the word "cultur" in a free-text note. The DAM's Indigeneity flag (CCS-55) has no source yet. | Collection teams; dev team | Gap: data |
| Indigenous names and terms | Help "Note on terminology" and "Note on language". The app shows names as the record holds them. | `help.html.erb` | No display rules (for example names of people who have died, Country names, language names with diacritics beyond the font). No Indigenous-names filter. | University with Indigenous advisers | Open |
| Offensive or outdated language in records (de-bias notices) | A record page whose displayed text (title, description, subjects, places, names, material) contains a term from `config/debias_terms.yml` shows a notice near the title with the term in context, the reason and any suggested alternative, marks the term where the record shows it (`<mark>` with a hidden "flagged term:", not colour alone), and links to the public page "About the language in our records" and the record's contact card. The record's text is never changed or hidden; only text the page shows is scanned. `bin/rails debias:import` and `debias:report` let the team load and review a list. | `debias_terms_test.rb`, `debias_terms_importer_test.rb`, `debias_notice_component_test.rb`, `debias_notices_test.rb`, `debias_performance_test.rb`, `system/debias_notices_test.rb` | **The list ships empty (one disabled made-up example), so no record is flagged yet.** The collections team must supply the terms and explanations and Indigenous advisers must review them, the notice and the page wording (all placeholder). Matching is by whole word or phrase: it misses variant spellings, cannot tell respectful or quoted use, and records have no language field to narrow by. Fields not yet in the index (notes, inscriptions) are not scanned. The results list and the search do not show the notice. | Collections team; Indigenous advisers; dev team | Partial (mechanism built, no list) |
| Deceased persons | Help has the note on names, images and voices of people who have died. `config/pages.yml` also holds an advisory for the Medical History Museum, which is not shown on any page now (collection pages redirect to results). | `help.html.erb`; `config/pages.yml` | No record is marked as showing a person who has died, and the Help note is not shown where the visitor meets the image. The Acknowledgement of Country is shown on the home page and in the footer. | University; dev team | Gap |
| Who decides | Not in the app. A request goes to the collection team; the team decides outside the site. | | Needs a written decision-maker per collection and per community, and a time limit. | University | Decision needed |
| Takedown and consultation | Removal is built (CCS-112): a command takes a record off every page and answer within about 30 seconds, with the reason, date and who kept. Help has a contact route. | `bin/rails records:suppress`, `records:suppressed` | No request form, no written process, no record of consultation. The index, the suggester, files and search-engine copies are not changed by the app (see remove-a-record.md). 410 page wording is placeholder. | University; dev team | Built, process not decided |
| Data sovereignty | Site data (guest data, requests) is in the University's Azure database; the catalogue is in the University's Solr. | `infra/azure/` | Where the Azure region is, and how that fits any community's data-sovereignty expectation, is a University decision. | University; dev team | Decision needed |
| Training AI on records | `noai` tags, `llms.txt` placeholder, listed crawlers blocked from assets. | `seo_files_test.rb` | Not a guarantee. | University | Decision needed |

## 4. Privacy (a checklist of questions, not a conclusion)

What the site stores, today:

| Data | Where | Personal? | Kept how long | Removed by |
|---|---|---|---|---|
| Session cookie `_ccs_session` (guest id, history ids, viewing choices, own request ids) | Browser | Pseudonymous | 30 days | Browser; Delete my data |
| `country_acknowledged` cookie | Browser | No | 1 day | Browser |
| `cc_cookie` cookie (the answer to the University's cookie notice: chosen categories, consent time, a random consent id; written by the notice's script) | Browser | No: no identifier of the visitor | 1 year (365 days) | Browser |
| `users` row (guest) | Database | Pseudonymous | Not limited | Delete my data |
| `bookmarks`, `lists`, `list_items`, `saved_searches` | Database | Pseudonymous | Not limited | Delete my data |
| `lists.share_token`, `description`, `cover_document_id` (galleries) | Database | Pseudonymous; a share link is a capability: anyone holding it can read the list, which names no owner | Until the owner stops sharing, makes a new link, deletes the list or uses Delete my data (all end the link at once) | Delete my data; the owner's Stop sharing. **Placeholder privacy wording on `/privacy`; the University must approve it** |
| Embed pages (`/embed/*`) and oEmbed | Response only; no cookie, no storage | Public data only (SharedMedia: no image for a withheld or sensitive record) | n/a | The only framable pages (`EMBED_FRAME_ANCESTORS`); noindex. The University should confirm that any site may embed |
| `searches` (words and filters) | Database | Words a visitor typed can be personal | Not limited (`blacklight:delete_old_searches` exists but is not scheduled) | Delete my data (own history); otherwise nothing |
| `record_views` (record id, day, number of views; for Trending) | Database | No: no visitor, session, cookie, address or user agent is stored, so no row can be traced to a person (`test/models/record_view_test.rb` fails if a column is added). Only human-looking requests for records that are open or view-only and not sensitive are counted | 35 days (`bin/rails record_views:prune`, scheduled; see `docs/similar-and-trending.md`) | Not needed (nothing is personal); the privacy notice and Delete my data say so |
| `access_requests` (name, email, organisation, reason, record) | Database | Yes | Not limited | Not by Delete my data. By staff on request. |
| Web server logs | Azure | Addresses and pages | Azure's setting | Not by the app |
| `sessionStorage` (open filters, one page) | Browser | No | Tab | Browser |

The form fields of an access request (name, organisation, reason, email) are now filtered from the Rails log.

Questions for the University's privacy office, to answer before the privacy notice is approved:

1. Does the Australian Privacy Principles (APP) collection notice (APP 5) need to appear on the access request form? The form's "How we use your details" section (placeholder wording) now links to the privacy page.
2. Is a name and email on an access request "personal information" the University must be able to return, correct (APP 12, 13) or delete on request? Who handles that, and in what time?
3. Is there a purpose limitation on requests (staff may use the details only to answer the request)?
4. How long are access requests, searches and guest rows kept? Is deleting guest data after N days of no use acceptable?
5. Are search words personal information? Is the site's logged search text covered by the University's logging policy?
6. Where is the data held, and does any of it leave Australia (APP 8)? (Azure region, any CDN, the University search at `search.unimelb.edu.au` which receives the search words of that box only.)
7. Is a privacy impact assessment needed?
8. Who is the contact for privacy requests: the Help contact, or the University privacy office?
9. Does the University's data-breach plan cover this site?

Gaps found:

- No retention limit on guest rows, searches or access requests. A scheduled prune task is a small job once the University chooses the period.
- Delete my data is for a person's own browser only. A request for access to the person's details held in access requests goes to staff.
- Deleted guest data may remain in database backups. The backup period is an Azure setting.

## 5. Cookies, accessibility, records management, security, third parties

| Area | How the app addresses it | Evidence | Gap | Owner | Status |
|---|---|---|---|---|---|
| Cookies and consent | **Every cookie the app sets, and whether it is essential** (listed in `CookieNotice::ESSENTIAL`, shown on `/privacy#cookies`; a test fails if a page sets a cookie that is not listed): `_ccs_session` (Rails session: guest id, search history ids, viewing choices, selection, own request ids, CSRF token; 30 days; every page; essential), `country_acknowledged` (1 day; set the first time the home page is shown, before the visitor presses Continue; essential), `cc_cookie` (the answer to the cookie notice, written by its script on Accept or Save; 1 year; `SameSite=Lax`, `Secure`, not `HttpOnly` as the script reads it; essential: without it the notice would return on every page). The server's cookies are first-party, `HttpOnly`, `SameSite=Lax` (and `Secure` over HTTPS). **No non-essential cookie exists**: no analytics, advertising or tracking cookie, no third-party request, nothing written to `localStorage`, and `sessionStorage` only for which filters were open, for one tab. **The notice is the University of Melbourne's own** (Dean, 4 Dec 2026; it replaced the CCS-471 notice): CookieConsent 3.1.0 (vendored, byte-identical to the University's copy on tags.tiqcdn.com, served by the site so the CSP stays `script-src 'self'`), with the University's configuration and stylesheet unchanged (`app/javascript/cookie_consent.js`, `app/assets/stylesheets/vendor/`). A bar at the foot of every page except `/embed/*` until answered; "Cookie preferences" opens a panel with Functional (always on), Advertising and Personalisation. Mode is opt-out (the University's choice for Australian visitors; it chooses by location, which this site cannot). The categories gate nothing because the site sets no such cookie; code that ever sets one must check the visitor's choice in `cc_cookie` first and be added to `CookieNotice::OPTIONAL`. | `/privacy`; `cookie_notice_test.rb` (model, integration), `cookie_consent_test.rb` (system with axe); `content_security_policy_test.rb` | The University must confirm that its notice's wording suits this site (it speaks of advertising and analytics the site does not do, and has two typos: "Adverting", "The help us"), that opt-out is right for visitors outside Australia, and decide whether University-wide analytics will be added. | University | Built; wording and decision open |
| Accessibility statement | `/accessibility`: aim of WCAG 2.2 AA, how it is checked, known limits, how to report. Placeholder wording. Linked from the footer ("Accessibility of this site"). The University's own accessibility page stays as the primary "Accessibility" footer link, because it is the University's statement and applies to all its sites; this page adds what is specific to this site. | `compliance_pages_test.rb` | No conformance claim is made, and none can be until an audit. | University | Done; wording open |
| WCAG automated checks | axe-core 4.14, in a real browser, on: home, help, the old search tips, Indigenous data and contact addresses (which redirect to Help), advanced search, search results, a record page, the new pages and two record pages (ICIP and no-rights). The shared check runs the WCAG 2.0 and 2.1 A and AA rules. The new pages and two records also pass the WCAG 2.2 AA rules and axe best practices (`assert_accessible tags: AXE_TAGS + WCAG22_TAGS`). A one-off run of 2.2 and best practice over home, help and advanced search passed; search results showed one heading-order best-practice finding (an `h5` in a result card), fixed by making the card title an `h3`; the browse and shared-list checks no longer skip that rule. | `test/system/accessibility_test.rb`, `compliance_pages_test.rb` | **Not tested**: screen reader use (NVDA, JAWS, VoiceOver); keyboard use beyond the focus tests; zoom to 400 and text spacing (a responsive test exists, not an axe rule); captions and transcripts for media; content in records (alt text from the catalogue); the image viewer for non-pointer users; the PDF and zip outputs; the access request form's error flow under a screen reader; and the other pages (lists, saved, history) under WCAG 2.2. Automated tools find roughly a third of problems. | University; dev team | Partial |
| Records management and takedown | None in the app. Records come from the University's source systems; a change there shows after the next ingest. Access requests are kept in the database. | | No retention schedule and no removal request form. Removals are logged in the database (`records:suppressed`). The app hides the record everywhere and drops it from caches and the sitemap; the source record, the Solr index, the suggester and search-engine copies still need handling (remove-a-record.md). | University; CCS-112 | Not in app |
| Security headers | Present already: `X-Frame-Options: SAMEORIGIN`, `X-Content-Type-Options: nosniff`, `Referrer-Policy: strict-origin-when-cross-origin`, `X-Permitted-Cross-Domain-Policies: none`, CSRF tokens, `HttpOnly` and `SameSite=Lax` cookies. Added: `Permissions-Policy` (camera, microphone, geolocation, payment, USB and others off; fullscreen and clipboard-write for self) and `Cross-Origin-Opener-Policy: same-origin` (`config/initializers/security_headers.rb`). HSTS comes from `RAILS_FORCE_SSL=true`, which the Azure deployment scripts set. | `security_headers_test.rb` | CSP is still report-only (see below). The session cookie is not marked `Secure` unless `force_ssl` is on. | Dev team | Partial |
| Content-Security-Policy | Report-only. Why not enforced: it has not been tried against every page in a browser with the console watched, and `style-src` still allows inline styles (Blacklight and the page markup set some). What changed: all five inline scripts in the layouts now carry the page's nonce, and a test fails if one does not. Enforcing is then one line (`content_security_policy_report_only = false`) after a pass over the pages. | `content_security_policy_test.rb`, `security_headers_test.rb` | A violation report address is not set; adding one would collect visitor addresses and needs the privacy decision. | Dev team | Partial |
| Third-party requests | Fonts, scripts, styles, icons and charts are served by the site. **Pictures are the exception (updated 27 Nov 2026):** object pictures load from the University's digital asset system (`unimelbourne.widen.net`), and the record page's "Stories from the collection" load each story's picture from the collection's own University site (`grainger.unimelb.edu.au`, behind Cloudflare, which may challenge the browser or set its own cookie; when it refuses, the page shows the record's own picture instead). Hosts that appear only as links a visitor chooses to follow: `www.unimelb.edu.au` and its subdomains (about, study, students, staff, research, library, giving, safety), `collections.mdhs.unimelb.edu.au`, `museumsandcollections.unimelb.edu.au`, `copyright.unimelb.edu.au`, `creativecommons.org` (licence links), `app.smartsheet.com` (a link in the page), and the social sites (`x.com`, `www.linkedin.com`, `www.instagram.com`, `www.facebook.com`) as footer links. The only form that sends data to another host is the University search box: it posts the typed words to `search.unimelb.edu.au`. | Audit of the rendered pages on 3 November 2026; pictures re-checked 27 Nov 2026 | Loading a page tells the University's own picture hosts the visitor's address. The University to confirm this is acceptable under the essential-cookies notice, or the story pictures move to the site's own host. The CSP `img-src` allows any HTTPS image so an external image in a catalogue field would load and tell its host the visitor's address: tighten once record images are known to be local. | Dev team; University | Open: confirm the University picture hosts |
| Export and deletion of personal data | Delete my data (guest data) and the access-request note. | `my_data_test.rb`, `compliance_pages_test.rb` | A visitor cannot download their own data. Only an organisation-run request covers access requests. | University; dev team | Partial |

## 6. Decisions the University must make

| # | Decision | Owner |
|---|---|---|
| 1 | Approve or replace every placeholder in section 7 | Privacy office; Indigenous advisers; collection teams; content team |
| 2 | Who decides access to ICIP and Community Restricted records, and how a community or Elder is consulted | Collections with Indigenous advisers |
| 3 | The access tier for each licence value, and for records with no licence | Collections, Copyright Office |
| 4 | Time limits to answer an access request, a complaint or a takedown request | Collections |
| 5 | Retention periods: guest rows, searches, access requests, server logs | Privacy office, records management |
| 6 | Whether a cookie banner or analytics notice is needed | Privacy office |
| 7 | Whether the University's pages (primary footer links) are enough alongside this site's two pages | Web team |
| 8 | The takedown and removal process and who can remove (CCS-112) | Collections, records management |
| 9 | Accessibility audit and conformance claim | Accessibility team |
| 10 | Whether metadata of on-request and ICIP records may be shown and exported | Collections with Indigenous advisers |
| 11 | Position on AI training on records and images | Copyright Office, Collections |
| 12 | Data location and sovereignty | IT, Indigenous advisers |

## 7. Placeholder wording needing approval

| Where | What |
|---|---|
| `app/views/pages/accessibility.html.erb` | The whole page, including the marked notice, the WCAG 2.2 AA aim, and the reply time and complaint route. |
| `config/locales/cookie_notice.en.yml` (`nexus_ccs.cookie_notice`) | The cookie list on `/privacy` (per-cookie purposes and lifetimes). The notice's own wording is the University's, in `app/javascript/cookie_consent.js`, copied unchanged from unimelb.edu.au. |
| `app/views/pages/privacy.html.erb` | The whole page, including cookie wording, retention (marked), logs (marked), the access requests paragraph and "Which records are most viewed" (the 35-day retention of the counts is marked). |
| `app/views/my_data/show.html.erb` and `nexus_ccs.my_data` in `config/locales/en.yml` | Delete my data wording. |
| `nexus_ccs.cultural_protocols` in `config/locales/en.yml` | The cultural protocols notice (title, three reasons, link text). Needs Indigenous advisers. |
| `nexus_ccs.rights.none_recorded` in `config/locales/en.yml` | "No licence or rights statement is recorded for this record. Ask the collection team before you reuse it." |
| `config/locales/seo.en.yml` (`accessibility`, `privacy`) | Search-engine descriptions of the two new pages. |
| `config/locales/debias.en.yml` and `app/views/pages/language_in_records.html.erb` | The de-bias notice and the "About the language in our records" page. Needs the collections team and Indigenous advisers; `config/debias_terms.yml` (the terms and their explanations) is empty until they supply it. |
| `config/featured.yml`, `nexus_ccs.discover` in `config/locales/discover.en.yml` | The featured records' blurbs and the Discover wording (Featured, Pick of the day, Trending). Placeholder until the collection teams supply the text. |
| Already in the app before this work | `nexus_ccs.bulk_download` limits; `seo.llms_txt.rights`; the Sensitivity rule. |

## 8. Where things are

| Thing | File |
|---|---|
| Access tiers | `app/models/access_policy.rb` |
| Sensitivity | `app/models/sensitivity.rb` |
| Cultural protocols notice | `app/components/nexus_ccs/cultural_protocols_notice_component.rb` |
| De-bias notice and term list | `app/models/debias_terms.rb`, `app/components/nexus_ccs/debias_notice_component.rb`, `config/debias_terms.yml`; how to supply terms: `docs/debias-terms.md` |
| Copyright and use section | `app/components/nexus_ccs/record_document_component.html.erb` |
| Accessibility and privacy pages | `app/views/pages/accessibility.html.erb`, `privacy.html.erb` |
| Delete my data | `app/controllers/my_data_controller.rb`, `app/models/my_data.rb`, `app/views/my_data/show.html.erb`; route `/my_data` inside the saved-records switch |
| Security headers | `config/initializers/security_headers.rb`, `content_security_policy.rb`, `filter_parameter_logging.rb` |
| Similar records, Featured, Trending, Pick of the day | `docs/similar-and-trending.md`; no withheld or sensitive record is listed in any of them (`app/models/discovery.rb`) |
| Robots and sitemap | `app/models/robots_policy.rb` (`/my_data` is personal), `app/models/sitemap.rb` (the two new pages are listed) |
| Cookie notice and cookie list | `app/javascript/cookie_consent.js` (the University's notice and its configuration), `vendor/javascript/cookieconsent.esm.js` (CookieConsent 3.1.0, MIT), `app/assets/stylesheets/vendor/cookieconsent.css` and `vendor/uom_cookie_consent.css` (the library's and the University's styles, unchanged), `app/views/layouts/_cookie_notice.html.erb` (only the test environment's off switch), `app/models/cookie_notice.rb` (the list of every cookie, for `/privacy`) |
| Footer links | `app/components/nexus_ccs/site_navigation.rb` (`FOOTER_LEGAL`) |

Related: `docs/seo-and-bot-controls.md`, `docs/performance.md` (CCS-71), CCS-112 (removal, a separate story), CCS-55 (Indigenous data filter, no data source yet).
