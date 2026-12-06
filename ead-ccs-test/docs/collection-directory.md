# All University collections

**Update 2026-12-07 (Dean):** no collection opens another site any more. Every collection on the home page and in the header's
Search collections menu opens its records in the search, filtered to it (`HomeCollections.path`).

- Records for four more collections were gathered from the University's Digitised Collections repository
  (digitised-collections.unimelb.edu.au, through its public interface at minerva-access.unimelb.edu.au/server/api) by
  `scripts/digitised-collections/build_harvested_rows.py` into `data/harvested.csv`: Architecture, Building and Planning Library Rare
  Material Collection (496), Archives and Special Collections (500), Law Rare Books Collection (111) and Dookie Campus Historical
  Collection (6). The script's `SCOPES` says which of the repository's sections belong to which collection, and `--limit` (500) is the
  most records one collection takes; Archives and Special Collections has about 48,000 more there. The picture is the repository's
  own small thumbnail (150 px), shown only for items it marks Open Access.
- Seven collections still have no records here, because no public catalogue of their items was found that allows automated reading:
  F.A. Singleton Earth Sciences Collection, Musical Instruments Collection: Rare and Historic Examples, Southbank Library Special
  Collections, Victorian College of the Arts Film and Television Archives (its archive needs a University login), Visual Cultures
  Resource Centre (its image database needs a University login), Veterinary Science Anatomy Collection and the MONIAC Economics Model
  Machine. Their search opens an empty results page that says "Records from the <collection> are not in Collections Navigator yet." and
  links to the collection's University page (`HomeCollections.not_here_yet`, `catalog/_zero_results`). They fill by themselves when
  rows filed under their name are added to `data/harvested.csv` (or arrive in an EMu, Vernon or DAM load).
- Victorian Collections has pages for Dookie, Law Rare Books, the Musical Instruments Collection and F.A. Singleton, but it refuses
  automated requests (403), so nothing was taken from it this time. Its records need its permission or an export.
- The live /2027 index is a snapshot file in the 2026 repository (`infra/azure/vm/data-2027/blacklight-core.jsonl.gz`): new harvested
  records go live when their documents are added to that file.

**Update 2026-11-17:** the home page no longer shows this list (the user asked for the "All collections" section and the older "Collections
currently available" section to be removed; the component and its styles are deleted). The list below still decides which collections
can be searched, and `UniversityCollections` still reads it.

The list holds every University cultural collection, not only the ones whose records are searchable here. It is
`config/university_collections.yml` (25 collections: the University Art Collection and the 24 on
museumsandcollections.unimelb.edu.au/collections, read 2026-11-16). Only names and web addresses are kept.

- A collection is searched in place when it has a landing page in `config/pages.yml` OR the index holds records whose `collection_ssim`
  is its name. The others link to their own website, under "Not in Collections Navigator yet" (placeholder wording).
- So when a collection's records are loaded, it moves to "search here" by itself within an hour (the counts are cached; a Solr outage
  is not cached, and then only the landing-page collections are searchable). No code change is needed.
- Its search is the `collection_ssim` filter, with the default "with images" filter off, so every record shows, with or without images.
  A search typed on that results page stays inside the collection (the search form carries the filter), and the collection also appears
  in the Collection facet.
- **The loaded records must carry the collection's name exactly as written in `config/university_collections.yml`** in `collection_ssim`
  (the CSV column `collection`; EMu and DAM loads use their own field). If the data spells it differently, add `facet_value: <spelling>`
  to that entry. A landing page (banner, blurb, named collections) is optional and is added in `config/pages.yml`.
- To add a collection: add it to the YAML (name and address). To make its records searchable: its records have to be in the index
  with that name in `collection_ssim`. That needs the data (an EMu, DAM or CSV load: see `docs/csv-upload.md`) and is the dev team's and the
  collection owner's work.
- Not on the University's page, but in the index: Indigenous Collections (1,540 records) and a few records with other collection names.
  They are not in this list; whether and how to show them is a decision for the collections team and Indigenous advisers.
- Known gap: the Visual Cultures Resource Centre and the MONIAC link to the collections index, not their own pages (no address found).
