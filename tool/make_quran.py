#!/usr/bin/env python3
"""يجهّز ملفات القرآن: النص، وفهرس البحث، والخط، ومواضع حروف كل كلمة.

python3 tool/make_quran.py <quran-uthmani.xml من تنزيل> <hafs.json من quran.ws/text> <amiri-quran.woff2>

النص من «تنزيل» كما هو حرفياً. الإملائي للبحث فقط ولا يُعرض.
"""
import json
import os
import sys
import xml.etree.ElementTree as ET

import uharfbuzz as hb
from fontTools import subset
from fontTools.ttLib import TTFont

xml, hafs, woff = sys.argv[1:]
OUT = 'assets/quran'
os.makedirs(OUT, exist_ok=True)

# ---- النص ----
root = ET.parse(xml).getroot()
suras = [(s.get('name'), [a.get('text') for a in s]) for s in root]
assert len(suras) == 114 and sum(len(a) for _, a in suras) == 6236
header = open(xml, encoding='utf8').read().split('<!--')[1].split('-->')[0].strip()
assert 'Tanzil Project' in header
with open(f'{OUT}/uthmani.txt', 'w', encoding='utf8') as f:
    f.write('\n'.join(t for _, ayat in suras for t in ayat))
with open(f'{OUT}/Tanzil-LICENSE.txt', 'w', encoding='utf8') as f:
    f.write(header + '\n')

h = json.load(open(hafs, encoding='utf8'))
starts = h['ayah_starts'] + [len(h['words'])]
assert len(starts) == 6237
plain = [' '.join(w for w in h['rasm_imlai'][a:b] if w) for a, b in zip(starts, starts[1:])]
# آيات بلا إملائي في المصدر، تُكتب هنا للبحث وحده.
for (sura, aya), text in {
    (3, 66): 'ها أنتم هؤلاء حاججتم فيما لكم به علم فلم تحاجون فيما ليس لكم به علم والله يعلم وأنتم لا تعلمون',
    (4, 109): 'ها أنتم هؤلاء جادلتم عنهم في الحياة الدنيا فمن يجادل الله عنهم يوم القيامة أم من يكون عليهم وكيلا',
    (27, 20): 'وتفقد الطير فقال ما لي لا أرى الهدهد أم كان من الغائبين',
    (28, 48): 'فلما جاءهم الحق من عندنا قالوا لولا أوتي مثل ما أوتي موسى أولم يكفروا بما أوتي موسى من قبل قالوا سحران تظاهرا وقالوا إنا بكل كافرون',
    (36, 22): 'وما لي لا أعبد الذي فطرني وإليه ترجعون',
    (43, 18): 'أومن ينشأ في الحلية وهو في الخصام غير مبين',
}.items():
    plain[sum(len(a) for _, a in suras[:sura - 1]) + aya - 1] = text
print('without search text:', [n for n, t in enumerate(plain) if not t])
with open(f'{OUT}/search.txt', 'w', encoding='utf8') as f:
    f.write('\n'.join(plain))
json.dump([[n, len(a)] for n, a in suras], open(f'{OUT}/suras.json', 'w', encoding='utf8'),
          ensure_ascii=False, separators=(',', ':'))

# ---- الخط: نسخة كاملة، ولكل رسم رمز خاص ليصله PDF ----
WAQF = {chr(c) for c in range(0x6D6, 0x6DD)}


def tokens(text):
    """الكلمات، وعلامة الوقف مع الكلمة التي قبلها."""
    out = []
    for w in text.split(' '):
        if out and all(c in WAQF or c == '\u06e9' for c in w):
            out[-1] += ' ' + w
        else:
            out.append(w)
    return out


words = sorted({w for _, ayat in suras for t in ayat for w in tokens(t)})
digits = str.maketrans('0123456789', '٠١٢٣٤٥٦٧٨٩')
extra = ['﴿', '﴾'] + ['\u06dd' + str(n).translate(digits) for n in range(1, 287)]

font = TTFont(woff)
font.flavor = None
temp = f'{OUT}/AmiriQuran.ttf'
font.save(temp)
order = font.getGlyphOrder()
face = hb.Font(hb.Face(hb.Blob.from_file_path(temp)))


def shape(text):
    buf = hb.Buffer()
    buf.add_str(text)
    # رقم الآية وزخرفته يُكتبان من اليسار كسائر الأرقام.
    side = 'ltr' if text[0] == '\u06dd' else 'rtl'
    buf.direction, buf.script, buf.language = side, 'Arab', 'ar'
    hb.shape(face, buf)
    x, out = 0, []
    for i, p in zip(buf.glyph_infos, buf.glyph_positions):
        assert i.codepoint != 0, text
        out.append((i.codepoint, x + p.x_offset, p.y_offset))
        x += p.x_advance
    return x, out


shaped = {w: shape(w) for w in words + extra}

# الكلمة وحدها ترسم كما ترسم داخل آيتها؟
space = shape(' ')[0]
odd = 0
for _, ayat in suras:
    for t in ayat:
        whole = shape(t)[0]
        parts = tokens(t)
        odd += abs(whole - sum(shaped[w][0] for w in parts) - space * (len(parts) - 1)) > 2
print('ayat whose width depends on neighbours:', odd)

used = sorted({g for _, run in shaped.values() for g, _, _ in run})
code = {g: 0xE000 + i for i, g in enumerate(used)}
assert len(used) < 6000
for table in font['cmap'].tables:
    if table.isUnicode() and table.format != 14:
        table.cmap.update({cp: order[g] for g, cp in code.items()})
font.save(temp)

data = {}
for w, (advance, run) in shaped.items():
    flat = [advance]
    for g, x, y in run:
        # الرسوم بلا رسم مرئي (المسافة) لا تُخزَّن.
        flat += [code[g] - 0xE000, x, y]
    data[w] = flat
top = max(font['glyf'][n].yMax for n in font.getGlyphOrder() if hasattr(font['glyf'][n], 'yMax'))
json.dump({'unitsPerEm': font['head'].unitsPerEm, 'space': space, 'words': data},
          open(f'{OUT}/shapes.json', 'w', encoding='utf8'), ensure_ascii=False, separators=(',', ':'))
print(len(words), 'words', len(used), 'glyphs', 'upm', font['head'].unitsPerEm, 'space', space,
      'asc/desc', font['hhea'].ascent, font['hhea'].descent)
