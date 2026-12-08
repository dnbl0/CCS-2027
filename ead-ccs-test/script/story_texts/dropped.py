"""Second check: what did the restructuring leave out of each story? Every left-out run of 12+ words must look like page
furniture: a picture caption, a running head or page number, or web-page leftovers. Anything else is flagged.
  python3 -I dropped.py TEXTS_DIR"""
import difflib, json, re, sys
from pathlib import Path

sys.argv = [sys.argv[0], sys.argv[1]]
D = Path(sys.argv[1])
exec((Path(__file__).parent / "check.py").read_text().split("report = {}")[0])

CAPTION = re.compile(r"\b(opposite|left|right|below|above|previous page|this page|top|bottom|overleaf|cover|far left|far right|"
                     r"centre|inset)\b|\bcm\b|\breg nos?\b|\baccession no\b|\bacc no\b|\bgift of\b|\bpurchased\b|\bcommissioned\b|"
                     r"\bphotograph by\b|\bcourtesy\b|\blicensed by\b|\bcollection university of melbourne\b|"
                     r"\bmhm\d|\bhfa\d|\b(19|20)\d\d \d{4}\b|grainger museum collection|zoology museum|installation view|photograph(ed|s)? by|"
                     r"\bengraver\b|\bon paper\b|\bwatercolour\b|\boil on\b|\bsilver gelatin\b|\bcontainer\b|\bphylum\b")
HEAD = re.compile(r"university of melbourne collections (issue|no)|^\d+$")
WEB = re.compile(r"\b(share|categories|tags|posted by|leave a comment|related|comments|subscribe|facebook|twitter|instagram|"
                 r"newsletter|cookie|copyright|privacy|menu|search|contact us|back to top|previous post|next post)\b")

batches = {i["id"]: i for n in range(1, 7) for i in json.load(open(D / f"batch{n}.json"))}
flags = {}
for out in sorted((D / "clean").glob("*.txt")):
    cid = out.stem
    s = words((D / "src" / f"{cid}.txt").read_text(errors="ignore"))
    author, body, article, notes = clean_words(out.read_text(errors="ignore"))
    title_words = set(words(batches[cid]["title"] + " " + author))
    if body.strip() == "NOT AN ARTICLE":
        continue
    covered = [False] * len(s)
    for b in difflib.SequenceMatcher(None, s, article + notes, autojunk=False).get_matching_blocks():
        for k in range(b.size):
            covered[b.a + k] = True
    i, odd = 0, []
    while i < len(s):
        if covered[i]:
            i += 1
            continue
        j = i
        while j < len(s) and not covered[j]:
            j += 1
        run = " ".join(s[i:j])
        furniture = CAPTION.search(run) or HEAD.search(run) or WEB.search(run) or \
            sum(w in title_words for w in s[i:j]) >= 0.8 * (j - i)   # the title and author, at the top or as a running head
        if j - i >= 12 and not furniture:
            odd.append(f"{j - i} words: {run}")
        i = j
    if odd:
        flags[cid] = {"title": batches[cid]["title"], "runs": odd}
print(f"{len(flags)} stories with a left-out run that does not look like page furniture")
for cid, f in flags.items():
    print("-", cid, f["title"][:60])
    for r in f["runs"][:4]:
        print("     ", r[:220])
