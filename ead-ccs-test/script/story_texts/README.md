# Story texts: how data/record-story-texts.jsonl is made and checked

The record-story map's stories (articles and blog posts that name a record) are read in full on Collections Navigator
(decision 26). `data/record-story-texts.jsonl` holds one line per story: `url`, `author`, `text`.

1. **Source text.** The 2026 repository's `ead-ccs-test/script/fetch_stories.py` saves each story's raw text (PDFs read with
   pdftotext, web pages' main text). Copy each story's file to `src/<md5 of its url>.txt` in a work folder, with batch files
   `batch1.json` … listing `id`, `url`, `title` and `type`.
2. **Restructure.** Each text is restructured following [RULES.md](RULES.md): paragraphs, headings, block quotations, lists,
   note marks and the notes restored; page furniture removed (running heads, page numbers, picture captions, pull quotes, site
   leftovers); the authors' words never changed. The results go to `clean/<id>.txt`.
3. **Check, word by word.** `python3 -I check.py <work folder>` passes a text only when every word appears in the source in the
   same order (a passage may be moved back into reading order only as a whole, word for word: a PDF column or page break) and
   no word is new. `python3 -I dropped.py <work folder>` lists every left-out run of 12+ words that does not look like page
   furniture; read each one.
4. **Write the data file** from the passing texts: `{"url", "author", "text"}` per line. `test/models/story_texts_test.rb`
   fails if a story the map shows has no text.

A passage the PDF extraction mixed line by line with another column cannot be found in order; check.py accepts it only when
every word of it, counted, comes from one nearby stretch of the source, and names it under "interleaved_passages".

The 8 Dec 2026 Grainger run (Enterprise-Services-Group/CCS-2026-MVP#303, 85 stories): the five Grainger Museum "From the
Collection" texts that left the map with #302 came back as they were checked on 7 Dec; one new text, the Grainger research hub's
"Percy Aldridge Grainger and the Sea Chanty Settings", restructured the same way and passing (in order 1.0, no unknown words; the
only left-out run is its byline, now the AUTHOR).

The 8 Dec 2026 run (the new map from Enterprise-Services-Group/CCS-2026-MVP#302, 79 stories): 24 new stories restructured the same
way, all passing; two have a mixed-column passage (the Ray Marginson interview, "Mystery and music in the anatomy museum").

The 7 Dec 2026 run: 60 stories, all passing; passages moved back into reading order where a PDF broke a column; lead paragraphs restored on two Grainger Museum pages, an
author biography on one article, and the list of Dr Joseph Brown's gifts kept as a list.
