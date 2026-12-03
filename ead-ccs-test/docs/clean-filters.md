# Cleaner filters: Materials / Medium and Nationality terms

Split out of the colour document on 3 Dec 2026, when browse by colour and "Looks similar" were removed (no approved Jira ticket; that
document is now [removed/colour-and-clean-up.md](removed/colour-and-clean-up.md)). The filter clean-up below stays.

## In plain language

- **Materials / Medium** filter: "paper, ink" and "oil on canvas" become separate terms ("paper", "ink", "oil", "canvas"), so one
  material is one choice instead of thousands of combinations.
- **Nationality** filter: free text such as "Australian composer and pianist" becomes "Australian"; "Swedish - American artist"
  becomes "Swedish" and "American"; "Born Germany. Lived and worked in Australia" becomes "German" and "Australian". Text that names no
  nationality on the list is left out of the filter and listed for review.

## Run order (on the owner's laptop)

After any `bin/rails dam:copy_index` and `bin/rails dam:write` (or `dam:sync`), with `DAM_SOLR_URL` set to the DAM sync's own core
([dam-sync.md](dam-sync.md)):

```
export DAM_SOLR_URL=http://127.0.0.1:8985/solr/blacklight-core
bin/rails index:normalise     # writes the Materials / Medium and Nationality terms (changed records only)
```

Then restart the site (it checks once, at start, whether the core has the new filter terms). The task can be run again at any time and
sends only the records whose fields changed. A new `dam:copy_index` drops these fields as it drops the DAM's: run it again. It prints the
most used terms and writes the nationality values it could not match to `tmp/nationality_unparsed.csv`, for the collections team.

## How it works

| Part | Where |
|---|---|
| Materials and nationality terms | `Normalise::Materials` (`config/materials.yml`: stop list and synonyms), `Normalise::Nationalities` (`config/nationalities.yml`: each nationality and the words that mean it), `Normalise::IndexWriter`, `rake index:normalise`: `material_term_ssim`, `nationality_term_ssim`, `normalise_digest_ssi` |
| Which field the two filters read | `NormalisedTerms`: the term field when the core has it, otherwise `material_ssim` / `nationality_ssim` as before (a core built by `collections:index`, as in CI). Asked of Solr once at start |

`config/materials.yml` and `config/nationalities.yml` are placeholders for the collections team: stop words, synonyms, and which words
mean which nationality. Cultural identities (for example Aboriginal and Torres Strait Islander peoples) are deliberately not on the
nationality list; that needs the collections team and Indigenous advisers.
