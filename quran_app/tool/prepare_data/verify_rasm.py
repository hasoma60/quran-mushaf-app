# -*- coding: utf-8 -*-
"""Full-Quran rasm cross-verification.

Compares every word of our bundled quran.db (KFGQPC text via quran.com)
against Tanzil's independently digitized Uthmani text, at letter-skeleton
level (rasm): all vowel/annotation marks stripped, letters kept.

Two comparisons per ayah:
  A) our text_uthmani  vs Tanzil
  B) our text_qpc_hafs (what adaptive mode displays) vs Tanzil
"""

import json
import os
import re
import sqlite3
import sys
import unicodedata

ROOT = os.path.dirname(os.path.abspath(__file__))

# كل علامات الضبط والتلاوة — يبقى الهيكل الحرفي فقط.
MARKS = re.compile(
    "[\u0610-\u061A\u0640\u064B-\u065F\u0670\u06D6-\u06ED\u08D3-\u08FF]"
)

# فوارق ترميز معروفة لا تغير الرسم:
# الهمزة علامة لاحقة على الرسم (تُحذف)، مقاعدها تُوحَّد،
# والياء الأخيرة تُكتب بترميزين (ى/ي) لنفس الصورة المطبوعة.
FOLD = {
    "ٱ": "ا",
    "أ": "ا",
    "إ": "ا",
    "آ": "ا",
    "ؤ": "و",
    "ئ": "ي",
    "ى": "ي",
    "ی": "ي",
    "ک": "ك",
    "ء": "",
    "﻿": "",
    "‏": "",
    "‎": "",
}


def skeleton(text):
    text = unicodedata.normalize("NFC", text or "")
    text = MARKS.sub("", text)
    text = "".join(FOLD.get(c, c) for c in text)
    return re.sub(r"\s+", " ", text).strip()


def load_ours(db_path):
    con = sqlite3.connect(db_path)
    rows = con.execute("""
        SELECT a.surah_id, a.ayah_num, w.text_uthmani, w.text_hafs
        FROM words w JOIN ayahs a ON a.id = w.ayah_id
        WHERE w.is_ayah_marker = 0
        ORDER BY w.id""").fetchall()
    con.close()
    ours_u, ours_h = {}, {}
    for s, n, tu, th in rows:
        ours_u.setdefault((s, n), []).append(tu or "")
        ours_h.setdefault((s, n), []).append(th or "")
    return ours_u, ours_h


def load_tanzil(path):
    d = json.load(open(path, encoding="utf-8"))
    out = {}
    for s in d["data"]["surahs"]:
        sid = s["number"]
        for a in s["ayahs"]:
            text = a["text"]
            if a["numberInSurah"] == 1 and sid not in (1, 9):
                # تنزيل يلحق البسملة بأول آية — نحذفها (٤ كلمات).
                words = text.split()
                if skeleton(" ".join(words[:4])) == skeleton(
                        "بِسْمِ ٱللَّهِ ٱلرَّحْمَٰنِ ٱلرَّحِيمِ"):
                    text = " ".join(words[4:])
            out[(sid, a["numberInSurah"])] = text
    return out


def main():
    ours_u, ours_h = load_ours(os.path.join(ROOT, "output", "quran.db"))
    tanzil = load_tanzil(os.path.join(ROOT, "cache", "tanzil_uthmani.json"))

    stats = {"ayahs": 0, "words": 0,
             "count_mismatch": [], "u_diff": [], "h_diff": []}

    for key in sorted(tanzil):
        t_words = [skeleton(w) for w in tanzil[key].split()]
        t_words = [w for w in t_words if w]
        o_u = [skeleton(w) for w in ours_u.get(key, [])]
        o_h = [skeleton(w) for w in ours_h.get(key, [])]
        stats["ayahs"] += 1
        stats["words"] += len(t_words)

        # مقارنة الهيكل الحرفي للآية كاملة (بلا فواصل) —
        # تحيّد فوارق تقسيم الكلمات وتكشف أي فرق في الحروف نفسها.
        t_joined = "".join(t_words).replace(" ", "")
        u_joined = "".join(o_u).replace(" ", "")
        h_joined = "".join(o_h).replace(" ", "")

        if len(t_words) != len(o_u):
            stats["count_mismatch"].append((key, len(t_words), len(o_u)))
        if t_joined != u_joined:
            stats["u_diff"].append((key, 0, t_joined[:60], u_joined[:60]))
        if t_joined != h_joined:
            stats["h_diff"].append((key, 0, t_joined[:60], h_joined[:60]))

    print(f"ayahs compared: {stats['ayahs']}")
    print(f"words compared: {stats['words']}")
    print(f"word-count mismatches: {len(stats['count_mismatch'])}")
    for k, t, o in stats["count_mismatch"][:10]:
        print(f"   {k[0]}:{k[1]} tanzil={t} ours={o}")
    print(f"uthmani rasm diffs: {len(stats['u_diff'])}")
    for k, i, tw, ow in stats["u_diff"][:20]:
        print(f"   {k[0]}:{k[1]} w{i}: tanzil={tw!r} ours={ow!r}")
    print(f"qpc-hafs rasm diffs: {len(stats['h_diff'])}")
    for k, i, tw, ow in stats["h_diff"][:20]:
        print(f"   {k[0]}:{k[1]} w{i}: tanzil={tw!r} ours={ow!r}")

    ok = (not stats["count_mismatch"] and not stats["u_diff"]
          and not stats["h_diff"])
    print("RESULT:", "IDENTICAL RASM" if ok else "DIFFERENCES FOUND")
    return 0 if ok else 1


if __name__ == "__main__":
    sys.exit(main())
