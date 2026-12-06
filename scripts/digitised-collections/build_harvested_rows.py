#!/usr/bin/env python3
"""Add records from the University's Digitised Collections repository to ead-ccs-test/data/harvested.csv.

For University collections with no EMu or Vernon export whose digitised items the Library publishes at
digitised-collections.unimelb.edu.au (DSpace; its public REST interface is on minerva-access.unimelb.edu.au/server/api).
SCOPES below says which of the repository's sections belong to which collection of config/home_collections.yml.

Each collection takes at most LIMIT records, shared evenly between its sections (and, inside a section, between the
repository collections that hold the items), in title order, so a re-run picks the same records. Only the catalogue
details are copied. The picture is the repository's own thumbnail, served by the repository, and only for items it
marks "Open Access".

Re-running replaces the rows of SOURCE (matched on source) and leaves every other row alone.
Then: bin/rails collections:index_harvested.
If the repository answers 429 or 5xx the script stops; it never retries around a refusal.

Usage:  python3 build_harvested_rows.py [--harvested ../../ead-ccs-test/data/harvested.csv] [--limit 500]
"""

import argparse
import csv
import json
import re
import sys
import time
import urllib.error
import urllib.parse
import urllib.request
from collections import OrderedDict
from pathlib import Path

API = "https://minerva-access.unimelb.edu.au/server/api"
USER_AGENT = "CollectionsNavigatorHarvester/1.0"
SOURCE = "University of Melbourne Digitised Collections"
PAUSE = 0.5
PAGE = 100
OPEN_ACCESS = "Open Access"
DESCRIPTION_LIMIT = 2000
COLUMNS = ["collection", "source", "id", "title", "description", "keywords", "registration_number", "date", "maker_or_collector",
           "place", "classification", "sub_collection", "image_url", "image_alt", "record_url", "file_name", "file_format"]

# collection (as config/home_collections.yml names it) => the repository sections (community or collection uuid) that hold its
# digitised items, and the repository collections left out of them.
SCOPES = OrderedDict([
    ("Architecture, Building and Planning Library Rare Material Collection", {
        "sections": [("Architecture, Building and Planning", "51f5ee90-0445-518d-95f2-738739e29113")],
        # students' recent coursework, not the Library's rare material
        "skip": {"Master of Urban Planning Research Reports"},
    }),
    ("Archives and Special Collections", {
        "sections": [
            ("University of Melbourne Archives: Featured Collections", "58a85cfd-2a05-59be-a1eb-5e81f54b6778"),
            ("Rare Book Collection", "ba8135fa-c935-58ce-b622-0e713f79ed21"),
            ("Rare Music Collection", "5e731ade-38ad-581b-b536-5d6eeed3efd5"),
            ("Rare East Asian Collection", "18830e05-0059-5141-af09-87ae9ff6e674"),
            ("Map Collection", "372e1475-3fa0-51c6-b7c0-a102f956fd75"),
            ("Print Collection", "c9a0bad2-010b-5268-8a41-e76fef76f90d"),
        ],
        "skip": set(),
    }),
    ("Dookie Campus Historical Collection", {
        "sections": [("Dookie Campus Historical Collection", "16d18922-ca5c-554a-b5ba-9022fc300a3c")],
        "skip": set(),
    }),
    ("Law Rare Books Collection", {
        "sections": [
            ("Law Rare Books", "37003871-5500-5042-ade6-bc73724b0eea"),
            ("Law Rare Book Digitised Items", "73e08222-4ebd-4909-a33c-4e005e5bd03b"),
        ],
        "skip": set(),
    }),
])


def get(url):
    request = urllib.request.Request(url, headers={"User-Agent": USER_AGENT, "Accept": "application/json"})
    time.sleep(PAUSE)
    try:
        with urllib.request.urlopen(request, timeout=90) as response:
            return json.load(response)
    except urllib.error.HTTPError as error:
        if error.code == 429 or error.code >= 500:
            sys.exit(f"The repository answered {error.code} for {url}. Stopped; try again later.")
        raise


def section_items(uuid, wanted):
    """The section's items in title order, at most `wanted` pages' worth (each with its thumbnail and owning collection)."""
    items, page = [], 0
    while len(items) < wanted:
        query = urllib.parse.urlencode([("scope", uuid), ("dsoType", "item"), ("size", PAGE), ("page", page),
                                        ("sort", "dc.title,ASC"), ("embed", "thumbnail"), ("embed", "owningCollection")])
        result = get(f"{API}/discover/search/objects?{query}")["_embedded"]["searchResult"]
        objects = result.get("_embedded", {}).get("objects", [])
        items.extend(found["_embedded"]["indexableObject"] for found in objects)
        page += 1
        if page >= result["page"]["totalPages"] or not objects:
            break
    return items


def shared_evenly(groups, limit):
    """Round-robin over the groups (lists), in their order, until `limit` are taken or all are empty."""
    taken, queues = [], [list(group) for group in groups if group]
    while queues and len(taken) < limit:
        for queue in list(queues):
            if len(taken) >= limit:
                break
            taken.append(queue.pop(0))
            if not queue:
                queues.remove(queue)
    return taken


def values(item, *fields):
    found = []
    for field in fields:
        for entry in item["metadata"].get(field, []):
            text = re.sub(r"\s+", " ", str(entry.get("value") or "")).strip()
            if text and text not in found:
                found.append(text)
    return found


def first(item, *fields):
    return next(iter(values(item, *fields)), "")


def clip(text, limit=DESCRIPTION_LIMIT):
    return text if len(text) <= limit else text[:limit].rsplit(" ", 1)[0] + " …"


def year_or_date(text):
    """dc.date.issued is a year, a date (1886-05-21) or a timestamp; the timestamp's clock time is dropped."""
    return re.sub(r"T\d{2}:\d{2}:\d{2}Z?$", "", text)


def thumbnail(item):
    if first(item, "melbourne.accessrights") != OPEN_ACCESS:
        return ""
    embedded = (item.get("_embedded") or {}).get("thumbnail") or {}
    return ((embedded.get("_links") or {}).get("content") or {}).get("href", "")


def owning_collection(item):
    return ((item.get("_embedded") or {}).get("owningCollection") or {}).get("name", "").strip()


def row(collection, item, section):
    title = first(item, "dc.title") or item.get("name", "").strip()
    if not title:
        return None
    owner = owning_collection(item)
    # the indexer splits keywords on commas and semicolons: a subject with a comma ("Barry, Redmond, Sir") would be cut up
    keywords = [subject for subject in values(item, "dc.subject") if "," not in subject and ";" not in subject]
    return {
        "collection": collection, "source": SOURCE, "id": item["uuid"], "title": title,
        "description": clip(first(item, "dc.description.abstract") or first(item, "dc.description")),
        "keywords": "; ".join(keywords), "registration_number": "",
        "date": year_or_date(first(item, "dc.date.issued", "dc.date.created")),
        "maker_or_collector": "; ".join(values(item, "dc.contributor.author", "dc.creator")),
        "place": first(item, "dc.coverage.spatial"), "classification": first(item, "dc.type"),
        "sub_collection": owner if owner and owner != collection else ("" if section == collection else section),
        "image_url": thumbnail(item), "image_alt": "",
        "record_url": first(item, "dc.identifier.uri") or f"https://hdl.handle.net/{item['handle']}",
        "file_name": "", "file_format": "",
    }


def harvest(limit):
    rows, seen = [], set()
    for collection, scope in SCOPES.items():
        sections = []
        for label, uuid in scope["sections"]:
            by_owner = OrderedDict()
            for item in section_items(uuid, limit):
                if owning_collection(item) not in scope["skip"]:
                    by_owner.setdefault(owning_collection(item), []).append((label, item))
            sections.append(shared_evenly(by_owner.values(), limit))
        count = 0
        for label, item in shared_evenly(sections, limit):
            built = row(collection, item, label)
            if built and built["id"] not in seen:
                seen.add(built["id"])
                rows.append(built)
                count += 1
        print(f"{count:5d}  {collection}", file=sys.stderr)
    return rows


def main():
    parser = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    default = Path(__file__).resolve().parents[2] / "ead-ccs-test" / "data" / "harvested.csv"
    parser.add_argument("--harvested", type=Path, default=default)
    parser.add_argument("--limit", type=int, default=500, help="most records for one collection")
    arguments = parser.parse_args()

    with arguments.harvested.open(encoding="utf-8-sig", newline="") as file:
        reader = csv.DictReader(file)
        if reader.fieldnames != COLUMNS:
            sys.exit(f"{arguments.harvested}: unexpected columns {reader.fieldnames}")
        kept = [existing for existing in reader if existing["source"] != SOURCE]

    added = harvest(arguments.limit)
    # as the file is kept: no byte-order mark, CRLF line ends, so the other sources' rows do not change
    with arguments.harvested.open("w", encoding="utf-8", newline="") as file:
        writer = csv.DictWriter(file, fieldnames=COLUMNS, lineterminator="\r\n")
        writer.writeheader()
        writer.writerows(kept + added)
    print(f"{len(added)} rows from {SOURCE}; {len(kept)} other rows kept.", file=sys.stderr)


if __name__ == "__main__":
    main()
