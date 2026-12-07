"""Fidelity check for restructured story texts: every word of the clean text must appear in the source, in the same order
(the restructuring may only drop page furniture and add markers). Also reports how much of the source was kept.
  python3 -I check.py TEXTS_DIR            (reads src/<id>.txt and clean/<id>.txt; writes report.json)"""
import json, re, sys
from pathlib import Path

D = Path(sys.argv[1])
MARKERS = re.compile(r"^(## |> )|\^(?=\d)", re.M)


def words(text):
    text = text.replace("­", "")
    text = re.sub(r"(\w)-\n(\w)", r"\1\2", text)          # a word broken across lines in the source
    text = re.sub(r"(?<=[^\W\d_])(?=\d)|(?<=\d)(?=[^\W\d_])", " ", text)  # a note number glued to a word ("works22")
    return re.findall(r"[^\W_]+", text.lower())


def clean_words(text):
    """The author, the body text, and the words of the article and of its notes (checked apart: a PDF may print its notes in a
    margin partway through the article, and the restructuring moves them to the end)."""
    head, _, body = text.partition("\n---\n")
    author = head.removeprefix("AUTHOR:").strip()
    article, _, notes = body.partition("\n## Notes")
    # note marks (^N) and note numbers ("N. ") are structure, not the authors' words: left out of the check
    strip = lambda t: re.sub(r"^(## |> |- )", "", re.sub(r"^\d+\.\s", "", re.sub(r"\^\d+", "", t), flags=re.M), flags=re.M)
    return author, body, words(strip(article)), words(strip(notes))


def subsequence(needle, hay):
    """How many of needle's words appear in hay in the same order (the longest common in-order match, so one stray word cannot
    throw the rest off), and where the first unmatched stretch starts (or None)."""
    import difflib
    joined = {}
    for i in range(len(hay) - 1):
        joined.setdefault(hay[i] + hay[i + 1], i)
    blocks = difflib.SequenceMatcher(None, needle, hay, autojunk=False).get_matching_blocks()
    covered = [False] * len(needle)
    for b in blocks:
        for k in range(b.size):
            covered[b.a + k] = True
    # a word the source split ("hard" "earned") or joined ("hardearned") still counts, where its neighbours matched
    for i, w in enumerate(needle):
        if not covered[i] and (w in joined or (i + 1 < len(needle) and w + needle[i + 1] in set(hay))):
            covered[i] = True
            if i + 1 < len(needle) and w + needle[i + 1] in set(hay):
                covered[i + 1] = True
    first = next((i for i, c in enumerate(covered) if not c), None)
    return sum(covered), first


def subsequence_greedy(needle, hay):
    """How many of needle's words are matched in order in hay, and the first unmatched position (or None)."""
    j, matched, first_miss, i = 0, 0, None, 0
    while i < len(needle):
        w = needle[i]
        pair = w + needle[i + 1] if i + 1 < len(needle) else None   # "hard" "earned" written for the source's "hardearned"
        k = j
        while k < len(hay) and hay[k] != w and hay[k] != pair:
            k += 1
        if k < len(hay):
            step = 2 if hay[k] == pair and hay[k] != w else 1
            matched += step
            j = k + 1
            i += step
            continue
        if first_miss is None:
            first_miss = i
        i += 1
    return matched, first_miss


def joined_ok(needle, hay):
    """Allow a source word split by a hyphen across lines to be written joined ("inter" "national" -> "international")."""
    joined = set(a + b for a, b in zip(hay, hay[1:]))
    return [w for w in needle if w in set(hay) or w in joined]


report = {}
for src in sorted((D / "src").glob("*.txt")):
    cid = src.stem
    out = D / "clean" / f"{cid}.txt"
    if not out.exists():
        report[cid] = {"status": "missing"}
        continue
    s = words(src.read_text(errors="ignore"))
    author, body, article, notes = clean_words(out.read_text(errors="ignore"))
    if body.strip() == "NOT AN ARTICLE":
        report[cid] = {"status": "not_an_article"}
        continue
    c = article + notes
    m1, miss1 = subsequence(article, s)
    # each note is checked on its own: a PDF may print its notes in two columns, and the restructuring puts them in number order
    note_lines = [words(re.sub(r"^\d+\.\s", "", line)) for line in body.partition("\n## Notes")[2].splitlines() if line.strip()]
    m2 = sum(subsequence(line, s)[0] for line in note_lines)
    matched = m1 + m2
    first_miss = miss1
    vocab = set(s) | set(a + b for a, b in zip(s, s[1:]))
    unknown = [w for i, w in enumerate(c) if w not in vocab and not any(w in v for v in (set(s),)) and
               not ((i + 1 < len(c) and w + c[i + 1] in vocab) or (i > 0 and c[i - 1] + w in vocab))]
    ok = matched / max(len(c), 1)
    kept = len(c) / max(len(s), 1)
    # Out-of-order words are allowed only as whole passages moved back into reading order (a PDF column or page break, or a
    # heading printed after the list it heads): each run of unmatched article words must appear, word for word, in the source.
    import difflib
    covered = [False] * len(article)
    for bl in difflib.SequenceMatcher(None, article, s, autojunk=False).get_matching_blocks():
        for k in range(bl.size):
            covered[bl.a + k] = True
    src_text = " " + " ".join(s) + " "
    runs, i = [], 0
    while i < len(article):
        if covered[i]:
            i += 1
            continue
        j = i
        while j < len(article) and not covered[j]:
            j += 1
        runs.append(article[i:j])
        i = j
    def in_source(run):
        """True when the run's words appear in order within a stretch of the source barely longer than the run (the source's
        note digits may sit between them)."""
        limit = len(run) + max(3, len(run) // 20)
        for start in (k for k, w in enumerate(s) if w == run[0]):
            k, n = start, 0
            while k < len(s) and k - start < limit and n < len(run):
                if s[k] == run[n]:
                    n += 1
                elif not s[k].isdigit():
                    break
                k += 1
            if n == len(run):
                return True
        return False
    moved = [r for r in runs if len(r) >= 3 and in_source(r)]
    stray = [r for r in runs if r not in moved and len(r) >= 3]
    ok_moved = not stray and sum(map(len, runs)) - sum(map(len, moved)) <= max(2, len(c) // 500)
    status = "pass" if (ok >= 0.998 or ok_moved) and not unknown and kept >= 0.55 else "fail"
    report[cid] = {"status": status, "in_order": round(ok, 4), "kept_of_source": round(kept, 3), "words": len(c),
                   "unknown_words": unknown[:10],
                   "first_out_of_order": " ".join(c[first_miss:first_miss + 12]) if first_miss is not None else None,
                   "author": author, "moved_passages": len(moved), "stray": [" ".join(r)[:120] for r in stray[:3]]}
json.dump(report, open(D / "report.json", "w"), indent=1)
from collections import Counter
print(Counter(r["status"] for r in report.values()))
for cid, r in report.items():
    if r["status"] not in ("pass", "missing"):
        print(cid, r)
