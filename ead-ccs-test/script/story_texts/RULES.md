# Restructuring story texts for reading on Collections Navigator

The University of Melbourne has permission to republish these articles and blog posts in full on its Collections Navigator site.
Each source file is the raw text extracted from the published article: a magazine PDF (lines wrapped at the printed column width,
with page furniture mixed in) or a web page (often one long run of text with no paragraph breaks, plus site leftovers).

Your job is ONLY to restore the article's structure. A script will afterwards check, word by word, that every word you write
appears in the source in the same order. Any rewording, correction, summary or added word fails that check.

## Absolute rules

1. Use the source's words exactly, in the source's order. Do not reword, correct spelling, modernise, expand abbreviations,
   translate, summarise or add words of your own. Keep the source's punctuation and capitalisation.
2. You MAY only: join lines into paragraphs; split a run of text into paragraphs where the article clearly starts a new one;
   remove things listed under "Remove"; join a sentence that was split by removed page furniture; and add the markers below.
3. A word broken across two lines with a hyphen at the line end (e.g. "inter-" / "national") may be joined as the source
   shows it when that is clearly one word ("international"); otherwise keep the hyphen.

## Markers (the only things you add)

- A blank line between paragraphs.
- `## ` before a real section heading that is in the source (a short line that heads a section). Not for the article title.
- `> ` before each paragraph of a block quotation that the source sets apart (an indented or separate quoted passage).
- `^N` immediately after the word or punctuation that carries an endnote number N in the source, e.g. `by John Longstaff (pictured right).^1 Painted`.
  In PDFs the number appears glued to the end of a word or sentence ("right).1 Painted"); in web pages often as "[1]" or a bare digit.
- `- ` before each item of a list that the source sets out as a list (e.g. a list of works given or exhibited, one work per
  item: artist, title, date, medium, size, reg. no.). Such a list is part of the article: keep every item, in the source's order.
- `## Notes` before the endnotes, then each note on its own line as `N. text` (numbered as in the source).

## Remove

- The article's title and subtitle at the very top (they are shown separately), and the author's name line at the top
  (put it in the AUTHOR header instead, see below).
- Running heads and footers repeated on pages: lines like "Cathleen Rosier, ‘Portrait of a collector’",
  "University of Melbourne Collections, issue 19, December 2016", "University of Melbourne Collections, Issue 5, November 2009".
- Page numbers standing on their own.
- Picture captions: blocks that describe an illustration, usually starting "Previous page:", "Opposite:", "Below:", "Above:",
  "Left:", "Right:", "Top:", "Bottom:", "This page:", "Front cover:", "Overleaf:", or a caption giving artist, title, date,
  medium, size, accession/Reg. no. and credit line for a picture. Remove the whole caption, including its continuation lines,
  and photo credits ("Photograph by …", "© …", "Licensed by …", "Reproduced courtesy …").
- Pull quotes: a sentence repeated from the body in large type. Keep the body occurrence; remove the repeat.
- Web page leftovers: navigation, "Share", "Categories", "Tags", "Posted by …", "Leave a comment", related-post lists,
  dates or bylines repeated at the very end, cookie text. Keep a byline/date at the end of a blog post only if it is
  the post's signature (e.g. "Nicholas Tammens, Client Services Officer, Grainger Museum") — put the author in the AUTHOR header.

## Keep

- All of the article's own body text, including quotations and lists.
- The endnotes / references (under `## Notes`).
- An author biography line at the end of a magazine article (e.g. "Dr Chris McAuliffe has been Director of …") as a final
  paragraph before the notes.

## Output file format

Write one file per story to the output folder named `<id>.txt` (the id from the batch file), in exactly this shape:

```
AUTHOR: <the author's name(s) as written in the source, or leave empty if none is given>
---
<first paragraph>

<second paragraph>

## A section heading

<paragraph with a note>^1 <continues>

## Notes
1. <note text>
2. <note text>
```

No other text, no commentary. If a source is not an article at all (e.g. only a list of links), write
`AUTHOR:` then `---` then the single line `NOT AN ARTICLE` and nothing else.
