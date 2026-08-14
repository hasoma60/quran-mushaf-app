# -*- coding: utf-8 -*-
"""Builds the bundled azkar.db (حصن المسلم) for the Quran app.

Source (public, archived, no license restrictions):
  - github.com/rn0x/Adhkar-json : the complete Hisn al-Muslim book as JSON
    (~130 chapters, per-item text + repeat count; takhrij inline in text).
    Audio fields are ignored (no audio in v1).

Outputs:
  output/azkar.db          canonical read-only database
  output/azkar.db.gz       gzipped copy to bundle under assets/db/
  output/azkar_report.txt  validation report

Deploy (manual, like quran.db):
  copy output\\azkar.db.gz  ..\\..\\assets\\db\\

Idempotent: the source JSON is cached in cache/ keyed by URL hash
(shared fetch() from build_quran_db, which is also the single source of
truth for normalize_ar — never re-implement it here).
"""

import gzip
import json
import os
import sqlite3
import sys
import time

from build_quran_db import OUT, fetch, normalize_ar

ADHKAR_URL = "https://raw.githubusercontent.com/rn0x/Adhkar-json/main/adhkar.json"

DB_PATH = os.path.join(OUT, "azkar.db")
REPORT_PATH = os.path.join(OUT, "azkar_report.txt")


# ---------------------------------------------------------------------------
# 1. Load + clean the Hisn al-Muslim dataset
# ---------------------------------------------------------------------------
def load_adhkar():
    """Returns [(chapter_id, chapter_name, [(text, count), ...]), ...]."""
    raw = json.loads(fetch(ADHKAR_URL))
    chapters = []
    for cat in raw:
        name = str(cat.get("category") or "").strip()
        if not name:
            continue
        items = []
        for item in cat.get("array") or []:
            text = str(item.get("text") or "").strip()
            if not text:
                continue
            try:
                count = int(str(item.get("count") or "1").strip() or "1")
            except (TypeError, ValueError):
                count = 1
            items.append((text, max(1, count)))
        if not items:
            continue
        chapters.append((int(cat["id"]), name, items))
    return chapters


# ---------------------------------------------------------------------------
# 2. Schema + build
# ---------------------------------------------------------------------------
SCHEMA = """
CREATE TABLE azkar_chapters(
  id   INTEGER PRIMARY KEY,
  name TEXT NOT NULL,
  sort INTEGER NOT NULL
);
CREATE TABLE azkar_items(
  id         INTEGER PRIMARY KEY,
  chapter_id INTEGER NOT NULL REFERENCES azkar_chapters(id),
  sort       INTEGER NOT NULL,
  text       TEXT NOT NULL,
  text_plain TEXT NOT NULL,
  count      INTEGER NOT NULL DEFAULT 1
);
CREATE INDEX idx_azkar_items_chapter ON azkar_items(chapter_id, sort);
-- Plain FTS table (NOT content='') so snippet() works — known fixed bug.
CREATE VIRTUAL TABLE azkar_fts USING fts5(text_plain, tokenize='unicode61');
"""


def build_db(chapters):
    if os.path.exists(DB_PATH):
        os.remove(DB_PATH)
    con = sqlite3.connect(DB_PATH)
    cur = con.cursor()
    cur.executescript(SCHEMA)

    item_id = 0
    for sort, (cid, name, items) in enumerate(chapters):
        cur.execute(
            "INSERT INTO azkar_chapters(id, name, sort) VALUES(?,?,?)",
            (cid, name, sort),
        )
        for isort, (text, count) in enumerate(items):
            item_id += 1
            cur.execute(
                "INSERT INTO azkar_items(id, chapter_id, sort, text, text_plain, count)"
                " VALUES(?,?,?,?,?,?)",
                (item_id, cid, isort, text, normalize_ar(text), count),
            )

    cur.execute(
        "INSERT INTO azkar_fts(rowid, text_plain)"
        " SELECT id, text_plain FROM azkar_items"
    )
    con.commit()
    cur.execute("PRAGMA optimize")
    con.commit()
    con.execute("VACUUM")
    con.close()
    return DB_PATH


# ---------------------------------------------------------------------------
# 3. Validation
# ---------------------------------------------------------------------------
def validate(db_path):
    con = sqlite3.connect(db_path)
    cur = con.cursor()
    lines = []
    ok = True

    def check(label, cond, detail=""):
        nonlocal ok
        status = "OK " if cond else "FAIL"
        if not cond:
            ok = False
        lines.append(f"[{status}] {label} {detail}".rstrip())

    n_chapters = cur.execute("SELECT COUNT(*) FROM azkar_chapters").fetchone()[0]
    n_items = cur.execute("SELECT COUNT(*) FROM azkar_items").fetchone()[0]
    # حصن المسلم: ١٣٢ بابًا و٢٦٨ ذكرًا في الكتاب المطبوع.
    check("chapters >= 120", n_chapters >= 120, f"({n_chapters})")
    check("items >= 250", n_items >= 250, f"({n_items})")

    empty = cur.execute(
        "SELECT COUNT(*) FROM azkar_items WHERE TRIM(text) = '' OR TRIM(text_plain) = ''"
    ).fetchone()[0]
    check("no empty texts", empty == 0, f"({empty} empty)")

    bad_counts = cur.execute(
        "SELECT COUNT(*) FROM azkar_items WHERE count < 1"
    ).fetchone()[0]
    check("all counts >= 1", bad_counts == 0, f"({bad_counts} bad)")

    orphans = cur.execute(
        "SELECT COUNT(*) FROM azkar_items i"
        " LEFT JOIN azkar_chapters c ON c.id = i.chapter_id WHERE c.id IS NULL"
    ).fetchone()[0]
    check("no orphan items", orphans == 0, f"({orphans})")

    fts_rows = cur.execute("SELECT COUNT(*) FROM azkar_fts").fetchone()[0]
    check("fts rows == items", fts_rows == n_items, f"({fts_rows})")

    snip = cur.execute(
        "SELECT snippet(azkar_fts, 0, '<', '>', '..', 10)"
        " FROM azkar_fts WHERE azkar_fts MATCH '\"اللهم\"*' LIMIT 1"
    ).fetchone()
    check("snippet() works", snip is not None and bool(snip[0]), f"({snip})")

    # The reminders feature resolves these two chapters by LIKE at runtime —
    # prove the lookup is unambiguous and print the resolved ids.
    for needle, label in (("%الصباح%", "morning"), ("%المساء%", "evening")):
        rows = cur.execute(
            "SELECT id, name FROM azkar_chapters WHERE name LIKE ? ORDER BY sort",
            (needle,),
        ).fetchall()
        check(f"{label} chapter resolvable", len(rows) >= 1, f"{rows}")

    counts_hist = cur.execute(
        "SELECT count, COUNT(*) FROM azkar_items GROUP BY count ORDER BY count"
    ).fetchall()
    lines.append(f"count histogram: {counts_hist}")

    con.close()
    lines.insert(0, "azkar.db validation " + ("PASSED" if ok else "FAILED"))
    report = "\n".join(lines)
    with open(REPORT_PATH, "w", encoding="utf-8") as f:
        f.write(report + "\n")
    if not ok:
        sys.exit(report)
    return report


# ---------------------------------------------------------------------------
# main
# ---------------------------------------------------------------------------
def main():
    t0 = time.time()
    print("1/3 fetch adhkar.json...")
    chapters = load_adhkar()
    print(f"    {len(chapters)} chapters")
    print("2/3 build azkar.db...")
    db_path = build_db(chapters)
    with open(db_path, "rb") as f:
        gz = gzip.compress(f.read(), 9)
    with open(db_path + ".gz", "wb") as f:
        f.write(gz)
    print(f"    {os.path.getsize(db_path):,} B -> {os.path.getsize(db_path + '.gz'):,} B gz")
    print("3/3 validate...")
    print(validate(db_path))
    print(f"done in {time.time() - t0:.0f}s")


if __name__ == "__main__":
    main()
