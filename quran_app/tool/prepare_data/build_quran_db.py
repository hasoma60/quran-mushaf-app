# -*- coding: utf-8 -*-
"""Builds the bundled quran.db for the Quran app from public sources.

Sources (all public, no auth):
  - api.quran.com/api/v4  : QPC Hafs word-by-word text, V2 glyph codes,
    15-line layout line numbers, page/juz/hizb/rub/sajdah metadata,
    Arabic tafsirs (Muyassar id=16, Ibn Kathir id=14), chapter metadata.
  - quran.ksu.edu.sa (Ayat, KSU): Arabic word meanings
    (معاني كلمات القرآن — «كلمات القرآن تفسير وبيان» لحسنين مخلوف).
  - github.com/mustafa0x/qpc-fonts : KFGQPC fonts (Hafs Uthmanic unicode,
    QPC V2 per-page mushaf fonts).

Outputs:
  output/quran.db            canonical read-only database
  output/report.txt          validation report
  output/normalization_golden.json  test vectors shared with the Dart side
  output/fonts/              downloaded fonts staged for the app

Idempotent: every HTTP response is cached in cache/ keyed by URL hash.
"""

import concurrent.futures as cf
import gzip
import hashlib
import json
import os
import re
import sqlite3
import sys
import time
import unicodedata
import urllib.request
import urllib.error

ROOT = os.path.dirname(os.path.abspath(__file__))
CACHE = os.path.join(ROOT, "cache")
OUT = os.path.join(ROOT, "output")
FONTS_OUT = os.path.join(OUT, "fonts")
API = "https://api.quran.com/api/v4"
AYAT = "https://quran.ksu.edu.sa/interface.php?ui=pc"
QPC_RAW = "https://raw.githubusercontent.com/mustafa0x/qpc-fonts/master"

os.makedirs(CACHE, exist_ok=True)
os.makedirs(OUT, exist_ok=True)
os.makedirs(FONTS_OUT, exist_ok=True)

UA = {"User-Agent": "QuranAppDataPipeline/1.0 (personal offline app)"}


def fetch(url, binary=False, retries=4):
    """GET with disk cache and retries."""
    key = hashlib.sha1(url.encode()).hexdigest()
    path = os.path.join(CACHE, key + (".bin" if binary else ".txt"))
    if os.path.exists(path) and os.path.getsize(path) > 0:
        with open(path, "rb") as f:
            data = f.read()
        return data if binary else data.decode("utf-8")
    last_err = None
    for attempt in range(retries):
        try:
            req = urllib.request.Request(url, headers=UA)
            with urllib.request.urlopen(req, timeout=60) as r:
                data = r.read()
            with open(path, "wb") as f:
                f.write(data)
            return data if binary else data.decode("utf-8")
        except Exception as e:  # noqa: BLE001
            last_err = e
            time.sleep(1.5 * (attempt + 1))
    raise RuntimeError(f"failed to fetch {url}: {last_err}")


def fetch_json(url):
    return json.loads(fetch(url))


# ---------------------------------------------------------------------------
# Arabic normalization — MUST stay in sync with lib/core/arabic/arabic_normalizer.dart
# ---------------------------------------------------------------------------
TASHKEEL = re.compile(
    "[\u0610-\u061A\u0640\u064B-\u065F\u0670\u06D6-\u06ED\u08D3-\u08FF]"
)
FOLD = {
    "أ": "ا", "إ": "ا", "آ": "ا", "ٱ": "ا", "ٱ": "ا",
    "ى": "ي", "ئ": "ي", "ؤ": "و", "ة": "ه",
    "ـ": "",
}


def normalize_ar(text):
    """Strip tashkeel/quranic marks/tatweel and fold letter variants."""
    if not text:
        return ""
    text = unicodedata.normalize("NFC", text)
    text = TASHKEEL.sub("", text)
    out = []
    for ch in text:
        out.append(FOLD.get(ch, ch))
    text = "".join(out)
    text = re.sub(r"\s+", " ", text).strip()
    return text


STRIP_HTML = re.compile(r"<[^>]+>")


def strip_html(text):
    return STRIP_HTML.sub(" ", text or "").strip()


# ---------------------------------------------------------------------------
# 1. Chapters + juz metadata
# ---------------------------------------------------------------------------
JUZ_NAMES = [
    "الأول", "الثاني", "الثالث", "الرابع", "الخامس", "السادس", "السابع",
    "الثامن", "التاسع", "العاشر", "الحادي عشر", "الثاني عشر", "الثالث عشر",
    "الرابع عشر", "الخامس عشر", "السادس عشر", "السابع عشر", "الثامن عشر",
    "التاسع عشر", "العشرون", "الحادي والعشرون", "الثاني والعشرون",
    "الثالث والعشرون", "الرابع والعشرون", "الخامس والعشرون",
    "السادس والعشرون", "السابع والعشرون", "الثامن والعشرون",
    "التاسع والعشرون", "الثلاثون",
]


def load_chapters():
    data = fetch_json(f"{API}/chapters?language=ar")["chapters"]
    rows = []
    for c in data:
        rows.append((
            c["id"], c["name_arabic"],
            "مكية" if c["revelation_place"] == "makkah" else "مدنية",
            c["verses_count"], c["pages"][0],
        ))
    return rows


# ---------------------------------------------------------------------------
# 2. Verses + words, page by page
# ---------------------------------------------------------------------------
WORD_FIELDS = "text_qpc_hafs,code_v2,v2_page,line_number,text_uthmani,char_type_name"
VERSE_FIELDS = "text_uthmani,chapter_id,hizb_number,rub_el_hizb_number,juz_number,sajdah_number"


def load_page(page):
    verses = []
    p = 1
    while True:
        url = (f"{API}/verses/by_page/{page}?language=ar&words=true"
               f"&word_fields={WORD_FIELDS}&fields={VERSE_FIELDS}"
               f"&per_page=50&page={p}")
        data = fetch_json(url)
        verses.extend(data["verses"])
        if not data["pagination"]["next_page"]:
            break
        p = data["pagination"]["next_page"]
    return page, verses


def load_all_pages():
    pages = {}
    with cf.ThreadPoolExecutor(max_workers=8) as ex:
        for page, verses in ex.map(load_page, range(1, 605)):
            pages[page] = verses
            done = len(pages)
            if done % 50 == 0:
                print(f"  pages fetched: {done}/604", flush=True)
    return pages


# ---------------------------------------------------------------------------
# 3. Word meanings (Ayat / ar_ma3any)
# ---------------------------------------------------------------------------

def load_word_meanings(chapter_count=114):
    """Returns {(sura, aya): [(phrase, meaning), ...]}"""
    result = {}

    def load_sura(s):
        if s < chapter_count:
            url = f"{AYAT}&do=tarjama&tafsir=ar_ma3any&b_sura={s}&b_aya=1&e_sura={s + 1}&e_aya=1&11"
        else:
            url = f"{AYAT}&do=tarjama&tafsir=ar_ma3any&b_sura={s}&b_aya=1&e_sura={s}&e_aya=7&11"
        data = fetch_json(url).get("tafsir", {})
        out = {}
        for key, val in data.items():
            text = (val or {}).get("text") or ""
            if not text.strip():
                continue
            sura, aya = key.split("_")
            entries = []
            for part in text.split("<br>"):
                part = strip_html(part).strip()
                if ":" in part:
                    phrase, meaning = part.split(":", 1)
                    entries.append((phrase.strip(), meaning.strip()))
                elif part and entries:
                    # continuation line of the previous meaning
                    p, m = entries[-1]
                    entries[-1] = (p, m + " " + part)
                elif part:
                    entries.append(("", part))
            if entries:
                out[(int(sura), int(aya))] = entries
        return out

    with cf.ThreadPoolExecutor(max_workers=6) as ex:
        for chunk in ex.map(load_sura, range(1, chapter_count + 1)):
            result.update(chunk)
    return result


# ---------------------------------------------------------------------------
# 4. Tafsirs
# ---------------------------------------------------------------------------
TAFSIR_BOOKS = [
    (16, "التفسير الميسر", 1),
    (14, "تفسير ابن كثير", 1),
]


def load_tafsir(resource_id):
    """Returns {verse_key: html_text} via the paginated by_chapter endpoint."""
    texts = {}

    def load_chapter(c):
        items = []
        p = 1
        while True:
            url = (f"{API}/tafsirs/{resource_id}/by_chapter/{c}"
                   f"?per_page=50&page={p}")
            data = fetch_json(url)
            items.extend(data.get("tafsirs", []))
            nxt = (data.get("pagination") or {}).get("next_page")
            if not nxt:
                break
            p = nxt
        return c, items

    with cf.ThreadPoolExecutor(max_workers=8) as ex:
        for c, items in ex.map(load_chapter, range(1, 115)):
            for item in items:
                key = item.get("verse_key")
                if key:
                    texts[key] = item.get("text") or ""
    return texts


# ---------------------------------------------------------------------------
# 5. Fonts
# ---------------------------------------------------------------------------

def download_fonts(skip_pages=False):
    hafs_dir = os.path.join(FONTS_OUT, "hafs")
    os.makedirs(hafs_dir, exist_ok=True)
    url = f"{QPC_RAW}/various/UthmanicHafs1%20Ver09.otf"
    data = fetch(url, binary=True)
    with open(os.path.join(hafs_dir, "UthmanicHafs1-Ver09.otf"), "wb") as f:
        f.write(data)
    print(f"  Hafs Uthmanic font: {len(data)} bytes")

    if skip_pages:
        return
    v2_dir = os.path.join(FONTS_OUT, "qpc_v2")
    os.makedirs(v2_dir, exist_ok=True)

    def dl(page):
        u = f"{QPC_RAW}/mushaf-v2/QCF2{page:03d}.ttf"
        d = fetch(u, binary=True)
        with open(os.path.join(v2_dir, f"QCF2{page:03d}.ttf"), "wb") as f:
            f.write(d)
        return len(d)

    total = 0
    with cf.ThreadPoolExecutor(max_workers=8) as ex:
        for i, n in enumerate(ex.map(dl, range(1, 605)), 1):
            total += n
            if i % 100 == 0:
                print(f"  V2 page fonts: {i}/604 ({total // 1024} KB)", flush=True)
    print(f"  V2 page fonts total: {total // (1024 * 1024)} MB")


# ---------------------------------------------------------------------------
# 6. Database build
# ---------------------------------------------------------------------------
SCHEMA = """
CREATE TABLE surahs(
  id INTEGER PRIMARY KEY, name_ar TEXT NOT NULL, revelation_place TEXT,
  ayah_count INTEGER NOT NULL, start_page INTEGER NOT NULL);
CREATE TABLE juzs(
  id INTEGER PRIMARY KEY, name_ar TEXT NOT NULL, first_ayah_id INTEGER NOT NULL);
CREATE TABLE ayahs(
  id INTEGER PRIMARY KEY, surah_id INTEGER NOT NULL, ayah_num INTEGER NOT NULL,
  page INTEGER NOT NULL, juz INTEGER NOT NULL, hizb INTEGER NOT NULL,
  rub INTEGER NOT NULL, sajdah INTEGER, text_uthmani TEXT NOT NULL,
  text_plain TEXT NOT NULL);
CREATE TABLE words(
  id INTEGER PRIMARY KEY, ayah_id INTEGER NOT NULL, pos INTEGER NOT NULL,
  page INTEGER NOT NULL, v2page INTEGER, line15 INTEGER,
  text_hafs TEXT NOT NULL, text_v2 TEXT, text_uthmani TEXT,
  is_ayah_marker INTEGER NOT NULL DEFAULT 0);
CREATE TABLE mushaf_lines(
  page INTEGER NOT NULL, line INTEGER NOT NULL, line_type TEXT NOT NULL,
  is_centered INTEGER NOT NULL DEFAULT 0, first_word_id INTEGER,
  last_word_id INTEGER, surah_id INTEGER,
  PRIMARY KEY(page, line));
CREATE TABLE word_glosses(
  id INTEGER PRIMARY KEY AUTOINCREMENT, ayah_id INTEGER NOT NULL,
  seq INTEGER NOT NULL, phrase TEXT NOT NULL, phrase_plain TEXT NOT NULL,
  meaning TEXT NOT NULL);
CREATE TABLE word_gloss_links(
  word_id INTEGER PRIMARY KEY, ayah_id INTEGER NOT NULL, seq INTEGER NOT NULL);
CREATE INDEX idx_links_ayah ON word_gloss_links(ayah_id);
CREATE TABLE tafsir_books(
  id INTEGER PRIMARY KEY, name_ar TEXT NOT NULL, bundled INTEGER NOT NULL);
CREATE TABLE tafsirs(
  id INTEGER PRIMARY KEY AUTOINCREMENT, book_id INTEGER NOT NULL,
  from_ayah_id INTEGER NOT NULL, to_ayah_id INTEGER NOT NULL, text TEXT NOT NULL);
CREATE INDEX idx_ayahs_page ON ayahs(page);
CREATE INDEX idx_ayahs_surah ON ayahs(surah_id, ayah_num);
CREATE INDEX idx_words_ayah ON words(ayah_id, pos);
CREATE INDEX idx_words_page ON words(page, id);
CREATE INDEX idx_glosses_ayah ON word_glosses(ayah_id, seq);
CREATE INDEX idx_tafsirs_lookup ON tafsirs(book_id, from_ayah_id, to_ayah_id);
CREATE VIRTUAL TABLE ayahs_fts USING fts5(
  text_plain, content='ayahs', content_rowid='id', tokenize='unicode61');
CREATE VIRTUAL TABLE tafsir_fts USING fts5(
  text_plain, tokenize='unicode61');
"""


def build_db(chapters, pages, meanings, tafsir_texts):
    db_path = os.path.join(OUT, "quran.db")
    if os.path.exists(db_path):
        os.remove(db_path)
    con = sqlite3.connect(db_path)
    cur = con.cursor()
    cur.executescript(SCHEMA)

    cur.executemany("INSERT INTO surahs VALUES(?,?,?,?,?)", chapters)

    ayah_key_to_id = {}
    juz_first = {}
    word_id = 0
    ayah_rows, word_rows = [], []

    for page in range(1, 605):
        for v in pages[page]:
            vid = v["id"]
            sura, aya = (int(x) for x in v["verse_key"].split(":"))
            ayah_key_to_id[v["verse_key"]] = vid
            juz = v["juz_number"]
            juz_first.setdefault(juz, vid)
            text_u = v["text_uthmani"]
            ayah_rows.append((
                vid, sura, aya, page, juz, v["hizb_number"],
                v["rub_el_hizb_number"], v.get("sajdah_number"),
                text_u, normalize_ar(text_u),
            ))
            for w in v["words"]:
                ctype = w.get("char_type_name")
                if ctype not in ("word", "end"):
                    continue
                word_id += 1
                word_rows.append((
                    word_id, vid, w["position"], page, w.get("v2_page"),
                    w.get("line_number"),
                    w.get("text_qpc_hafs") or w.get("text_uthmani") or "",
                    w.get("code_v2"), w.get("text_uthmani"),
                    1 if ctype == "end" else 0,
                ))

    cur.executemany("INSERT INTO ayahs VALUES(?,?,?,?,?,?,?,?,?,?)", ayah_rows)
    cur.executemany("INSERT INTO words VALUES(?,?,?,?,?,?,?,?,?,?)", word_rows)
    cur.executemany(
        "INSERT INTO juzs VALUES(?,?,?)",
        [(j, f"الجزء {JUZ_NAMES[j - 1]}", juz_first[j]) for j in sorted(juz_first)],
    )

    # mushaf_lines: lines occupied by words in the V2 (1421H) print —
    # keyed by the word's v2page so glyphs always pair with their page font.
    # gaps at a surah start are surah_name / basmallah lines.
    cur.execute("""
      SELECT w.v2page, w.line15, MIN(w.id), MAX(w.id)
      FROM words w WHERE w.line15 IS NOT NULL AND w.v2page IS NOT NULL
      GROUP BY w.v2page, w.line15 ORDER BY w.v2page, w.line15""")
    occupied = cur.fetchall()
    line_rows = []
    by_page = {}
    for page, line, first_w, last_w in occupied:
        by_page.setdefault(page, []).append((line, first_w, last_w))
    # first word of every surah: its v2 page and line
    cur.execute("""
      SELECT a.surah_id, w.v2page, MIN(w.line15)
      FROM words w JOIN ayahs a ON a.id = w.ayah_id
      WHERE a.ayah_num = 1 AND w.pos = 1 AND w.v2page IS NOT NULL
      GROUP BY a.surah_id""")
    surah_starts = cur.fetchall()
    starts_by_page = {}
    for surah_id, page, first_line in surah_starts:
        starts_by_page.setdefault(page, []).append((surah_id, first_line))
    for page, lines in by_page.items():
        present = {l for l, _, _ in lines}
        for line, first_w, last_w in lines:
            line_rows.append((page, line, "ayah", 0, first_w, last_w, None))
        for surah_id, first_line in starts_by_page.get(page, []):
            header_line = first_line - 2
            basmala_line = first_line - 1
            if surah_id not in (1, 9):
                if basmala_line >= 1 and basmala_line not in present:
                    line_rows.append(
                        (page, basmala_line, "basmallah", 1, None, None, surah_id))
                    present.add(basmala_line)
                if header_line >= 1 and header_line not in present:
                    line_rows.append(
                        (page, header_line, "surah_name", 1, None, None, surah_id))
                    present.add(header_line)
            else:
                if basmala_line >= 1 and basmala_line not in present:
                    line_rows.append(
                        (page, basmala_line, "surah_name", 1, None, None, surah_id))
                    present.add(basmala_line)
    cur.executemany(
        "INSERT OR IGNORE INTO mushaf_lines VALUES(?,?,?,?,?,?,?)", line_rows)

    # word glosses
    gloss_rows = []
    for (sura, aya), entries in meanings.items():
        vid = ayah_key_to_id.get(f"{sura}:{aya}")
        if not vid:
            continue
        for seq, (phrase, meaning) in enumerate(entries):
            gloss_rows.append((vid, seq, phrase, normalize_ar(phrase), meaning))
    cur.executemany(
        "INSERT INTO word_glosses(ayah_id, seq, phrase, phrase_plain, meaning)"
        " VALUES(?,?,?,?,?)", gloss_rows)

    # ربط كل شرح بكلمات الآية الفعلية (مع التسامح في سوابق الكلمة و/ف/ال...)
    def token_variants(t):
        vs = {t}
        for pre in ("و", "ف"):
            if t.startswith(pre) and len(t) > 2:
                vs.add(t[1:])
        more = set()
        for v in vs:
            for pre in ("ال", "لل", "ب", "ل", "ك"):
                if v.startswith(pre) and len(v) - len(pre) >= 2:
                    more.add(v[len(pre):])
        return vs

    cur.execute("""SELECT w.id, w.ayah_id, w.text_uthmani FROM words w
                   WHERE w.is_ayah_marker = 0 ORDER BY w.id""")
    words_by_ayah = {}
    for wid, aid, wtext in cur.fetchall():
        words_by_ayah.setdefault(aid, []).append(
            (wid, normalize_ar(wtext or "")))

    link_rows = []
    linked = set()
    cur.execute(
        "SELECT ayah_id, seq, phrase_plain FROM word_glosses ORDER BY ayah_id, seq")
    for aid, seq, phrase_plain in cur.fetchall():
        ptoks = [t for t in phrase_plain.split() if len(t) >= 2]
        if not ptoks:
            continue
        pvariants = [token_variants(t) for t in ptoks]
        for wid, wplain in words_by_ayah.get(aid, []):
            if wid in linked or not wplain:
                continue
            wv = token_variants(wplain)
            if any(wv & pv for pv in pvariants):
                link_rows.append((wid, aid, seq))
                linked.add(wid)
    cur.executemany(
        "INSERT OR IGNORE INTO word_gloss_links VALUES(?,?,?)", link_rows)

    # tafsirs — compress consecutive verses sharing identical text
    cur.executemany("INSERT INTO tafsir_books VALUES(?,?,?)", TAFSIR_BOOKS)
    for book_id, texts in tafsir_texts.items():
        run_start = run_end = None
        run_text = None
        rows = []

        def flush():
            if run_text is not None and run_text.strip():
                rows.append((book_id, run_start, run_end, run_text))

        id_to_key = {i: k for k, i in ayah_key_to_id.items()}
        # القرآن.كوم يذكر التفسير المجمّع عند أول آية في المجموعة فقط —
        # نمدّ النص للآيات التالية داخل السورة حتى المدخل التالي.
        carry_text = ""
        carry_surah = None
        for vid in sorted(id_to_key):
            key = id_to_key[vid]
            surah = key.split(":")[0]
            if surah != carry_surah:
                carry_surah = surah
                carry_text = ""
            explicit = texts.get(key, "").strip()
            if explicit:
                carry_text = explicit
            text = carry_text
            if text == run_text and run_end == vid - 1:
                run_end = vid
                continue
            flush()
            run_start = run_end = vid
            run_text = text
        flush()
        cur.executemany(
            "INSERT INTO tafsirs(book_id, from_ayah_id, to_ayah_id, text)"
            " VALUES(?,?,?,?)", rows)

    # FTS
    cur.execute(
        "INSERT INTO ayahs_fts(rowid, text_plain)"
        " SELECT id, text_plain FROM ayahs")
    cur.execute("SELECT id, text FROM tafsirs")
    fts_rows = [(tid, normalize_ar(strip_html(t))) for tid, t in cur.fetchall()]
    cur.executemany(
        "INSERT INTO tafsir_fts(rowid, text_plain) VALUES(?,?)", fts_rows)

    con.commit()
    cur.execute("PRAGMA optimize")
    con.execute("VACUUM")
    con.close()
    return db_path


# ---------------------------------------------------------------------------
# 7. Validation + goldens
# ---------------------------------------------------------------------------

def validate(db_path):
    con = sqlite3.connect(db_path)
    q = con.execute
    lines = []

    def check(label, actual, expect=None):
        ok = "OK " if (expect is None or actual == expect) else "FAIL"
        lines.append(f"[{ok}] {label}: {actual}" + (f" (expected {expect})" if expect is not None else ""))

    check("surahs", q("SELECT COUNT(*) FROM surahs").fetchone()[0], 114)
    check("ayahs", q("SELECT COUNT(*) FROM ayahs").fetchone()[0], 6236)
    check("pages", q("SELECT COUNT(DISTINCT page) FROM ayahs").fetchone()[0], 604)
    check("juzs", q("SELECT COUNT(*) FROM juzs").fetchone()[0], 30)
    check("words", q("SELECT COUNT(*) FROM words").fetchone()[0])
    check("ayah markers", q("SELECT COUNT(*) FROM words WHERE is_ayah_marker=1").fetchone()[0], 6236)
    check("glossed ayahs", q("SELECT COUNT(DISTINCT ayah_id) FROM word_glosses").fetchone()[0])
    check("glosses", q("SELECT COUNT(*) FROM word_glosses").fetchone()[0])
    check("gloss-linked words", q("SELECT COUNT(*) FROM word_gloss_links").fetchone()[0])
    unlinked = q("""SELECT COUNT(*) FROM word_glosses g WHERE NOT EXISTS(
                    SELECT 1 FROM word_gloss_links l
                    WHERE l.ayah_id=g.ayah_id AND l.seq=g.seq)""").fetchone()[0]
    check("glosses with no linked word", unlinked)
    for bid, name, _ in TAFSIR_BOOKS:
        n = q("SELECT COUNT(*) FROM tafsirs WHERE book_id=?", (bid,)).fetchone()[0]
        cov = q("""SELECT COUNT(*) FROM ayahs a WHERE EXISTS(
                   SELECT 1 FROM tafsirs t WHERE t.book_id=? AND
                   a.id BETWEEN t.from_ayah_id AND t.to_ayah_id)""", (bid,)).fetchone()[0]
        check(f"tafsir '{name}' rows/coverage", f"{n}/{cov}")
    snip = q("""SELECT snippet(tafsir_fts, 0, '<', '>', '..', 10)
                FROM tafsir_fts WHERE tafsir_fts MATCH '"يخادعون"*' LIMIT 1""").fetchone()
    check("tafsir snippet non-null for يخادعون", snip is not None and snip[0] is not None, True)
    hits = q("SELECT rowid FROM ayahs_fts WHERE ayahs_fts MATCH 'انشقت'").fetchall()
    keys = {
        q("SELECT surah_id || ':' || ayah_num FROM ayahs WHERE id=?", (h[0],)).fetchone()[0]
        for h in hits
    }
    check("FTS 'انشقت' includes 84:1", "84:1" in keys, True)
    p589 = q("SELECT COUNT(*) FROM words WHERE page=589 AND is_ayah_marker=0").fetchone()[0]
    check("page 589 word count", p589)
    first589 = q("""SELECT w.text_uthmani FROM words w
                    JOIN ayahs a ON a.id=w.ayah_id
                    WHERE w.page=589 AND a.surah_id=84 AND a.ayah_num=1
                    ORDER BY w.pos LIMIT 3""").fetchall()
    check("589 starts with إذا السماء انشقت", " ".join(normalize_ar(r[0]) for r in first589))
    size = os.path.getsize(db_path)
    check("db size MB", round(size / 1048576, 1))
    con.close()
    report = "\n".join(lines)
    with open(os.path.join(OUT, "report.txt"), "w", encoding="utf-8") as f:
        f.write(report)
    return report


def write_goldens():
    cases = [
        "ٱلرَّحْمَـٰنِ", "يَـٰٓأَيُّهَا", "إِذَا ٱلسَّمَآءُ ٱنشَقَّتْ",
        "قُلْ هُوَ ٱللَّهُ أَحَدٌ", "ٱلْحَمْدُ لِلَّهِ رَبِّ ٱلْعَـٰلَمِينَ",
        "مُّطَّهَّرَةٞ", "شَىْءٖ", "ؤلئك", "ملئكة", "مكة المكرمة",
    ]
    golden = [{"input": c, "normalized": normalize_ar(c)} for c in cases]
    with open(os.path.join(OUT, "normalization_golden.json"), "w", encoding="utf-8") as f:
        json.dump(golden, f, ensure_ascii=False, indent=2)


def main():
    t0 = time.time()
    skip_fonts = "--skip-fonts" in sys.argv
    print("1/6 chapters...")
    chapters = load_chapters()
    print("2/6 verses+words (604 pages)...")
    pages = load_all_pages()
    print("3/6 word meanings (Ayat ar_ma3any)...")
    meanings = load_word_meanings()
    print(f"   glossed ayahs: {len(meanings)}")
    print("4/6 tafsirs...")
    tafsir_texts = {}
    for tid, name, _ in TAFSIR_BOOKS:
        tafsir_texts[tid] = load_tafsir(tid)
        print(f"   {name}: {len(tafsir_texts[tid])} verse texts")
    print("5/6 building quran.db...")
    db_path = build_db(chapters, pages, meanings, tafsir_texts)
    with open(db_path, "rb") as f:
        gz = gzip.compress(f.read(), 9)
    with open(db_path + ".gz", "wb") as f:
        f.write(gz)
    write_goldens()
    print("6/6 fonts...")
    download_fonts(skip_pages=skip_fonts)
    print(validate(db_path))
    print(f"done in {time.time() - t0:.0f}s")


if __name__ == "__main__":
    main()
