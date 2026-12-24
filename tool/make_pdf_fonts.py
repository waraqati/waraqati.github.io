#!/usr/bin/env python3
"""يجهّز خطوط PDF: يضيف أشكال الحروف المتصلة الناقصة ويستخرج مواضع التشكيل.

الاستعمال: python3 tool/make_pdf_fonts.py <Cairo-400.ttf> <Cairo-700.ttf> <DejaVuSans.ttf>
"""
import json
import sys

from fontTools import subset
from fontTools.ttLib import TTFont

# الحرف: (منفصل، نهائي، ابتدائي، وسطي)
FORMS = {}
code = 0xFE80
for letter, count in [
    (0x621, 1), (0x622, 2), (0x623, 2), (0x624, 2), (0x625, 2), (0x626, 4),
    (0x627, 2), (0x628, 4), (0x629, 2), (0x62A, 4), (0x62B, 4), (0x62C, 4),
    (0x62D, 4), (0x62E, 4), (0x62F, 2), (0x630, 2), (0x631, 2), (0x632, 2),
    (0x633, 4), (0x634, 4), (0x635, 4), (0x636, 4), (0x637, 4), (0x638, 4),
    (0x639, 4), (0x63A, 4), (0x641, 4), (0x642, 4), (0x643, 4), (0x644, 4),
    (0x645, 4), (0x646, 4), (0x647, 4), (0x648, 2), (0x649, 2), (0x64A, 4),
]:
    FORMS[letter] = [code + i for i in range(count)]
    code += count
assert code == 0xFEF5
FORMS.update({
    0x67E: [0xFB56 + i for i in range(4)],
    0x686: [0xFB7A + i for i in range(4)],
    0x698: [0xFB8A, 0xFB8B],
    0x6A4: [0xFB6A + i for i in range(4)],
    0x6A9: [0xFB8E + i for i in range(4)],
    0x6AF: [0xFB92 + i for i in range(4)],
    0x6CC: [0xFBFC + i for i in range(4)],
})
MARKS = [*range(0x64B, 0x656), 0x670]


def single(font, tag):
    table = font['GSUB'].table
    out = {}
    for record in table.FeatureList.FeatureRecord:
        if record.FeatureTag != tag:
            continue
        for i in record.Feature.LookupListIndex:
            for sub in table.LookupList.Lookup[i].SubTable:
                sub = getattr(sub, 'ExtSubTable', sub)
                if sub.LookupType == 1:
                    out.update(sub.mapping)
    return out


def point(anchor):
    return [anchor.XCoordinate, anchor.YCoordinate]


def anchors(font, cmap):
    names = {}
    for cp, name in cmap.items():
        names.setdefault(name, []).append(cp)
    data = {'base': {}, 'lig': {}, 'mark': {}, 'stack': {}}
    fatha, kasra = cmap[0x64E], cmap[0x650]
    for lookup in font['GPOS'].table.LookupList.Lookup:
        for sub in lookup.SubTable:
            sub = getattr(sub, 'ExtSubTable', sub)
            if sub.LookupType in (4, 5):
                marks = dict(zip(sub.MarkCoverage.glyphs, sub.MarkArray.MarkRecord))
                if fatha not in marks:
                    continue
                top = marks[fatha].Class
                low = marks[kasra].Class if kasra in marks else None
                for glyph, rec in marks.items():
                    for cp in names.get(glyph, []):
                        if cp in MARKS and rec.Class in (top, low):
                            data['mark'][cp] = [int(rec.Class == low), *point(rec.MarkAnchor)]

                def pair(record_anchors):
                    a = record_anchors[top]
                    b = record_anchors[low] if low is not None else None
                    return [point(a) if a else None, point(b) if b else None]

                if sub.LookupType == 4:
                    for glyph, rec in zip(sub.BaseCoverage.glyphs, sub.BaseArray.BaseRecord):
                        for cp in names.get(glyph, []):
                            if 0x621 <= cp <= 0x6FF or cp >= 0xFB50:
                                data['base'][cp] = pair(rec.BaseAnchor)
                else:
                    for glyph, rec in zip(sub.LigatureCoverage.glyphs, sub.LigatureArray.LigatureAttach):
                        for cp in names.get(glyph, []):
                            data['lig'][cp] = [pair(c.LigatureAnchor) for c in rec.ComponentRecord]
            elif sub.LookupType == 6:
                # حركة فوق شدّة: موضع الحركة على الشدّة، ونقطة الارتكاز في الحركة.
                firsts = dict(zip(sub.Mark1Coverage.glyphs, sub.Mark1Array.MarkRecord))
                seconds = dict(zip(sub.Mark2Coverage.glyphs, sub.Mark2Array.Mark2Record))
                shadda = seconds.get(cmap[0x651])
                if not shadda:
                    continue
                for glyph, rec in firsts.items():
                    base = shadda.Mark2Anchor[rec.Class]
                    for cp in names.get(glyph, []):
                        if cp in MARKS and base:
                            data['stack'][cp] = [
                                base.XCoordinate - rec.MarkAnchor.XCoordinate,
                                base.YCoordinate - rec.MarkAnchor.YCoordinate,
                            ]
    return data


def prepare(source, name):
    font = TTFont(source)
    cmap = font.getBestCmap()
    tables = [single(font, t) for t in ('fina', 'init', 'medi')]
    added = {}
    for letter, forms in FORMS.items():
        base = cmap.get(letter)
        if base is None:
            continue
        glyphs = [base] + [t.get(base, base) for t in tables]
        for cp, glyph in zip(forms, glyphs):
            if cp not in cmap:
                added[cp] = glyph
    for table in font['cmap'].tables:
        if table.isUnicode() and table.format != 14:
            table.cmap.update(added)
    cmap = font.getBestCmap()
    missing = [hex(cp) for forms in FORMS.values() for cp in forms if cp not in cmap]
    lam_alef = [hex(cp) for cp in range(0xFEF5, 0xFEFD) if cp not in cmap]
    data = anchors(font, cmap)
    data['unitsPerEm'] = font['head'].unitsPerEm
    for tag in ('GSUB', 'GPOS', 'GDEF', 'STAT', 'DSIG'):
        if tag in font:
            del font[tag]
    font.save(f'assets/pdf/{name}.ttf')
    with open(f'assets/pdf/{name}.json', 'w') as out:
        json.dump(data, out, separators=(',', ':'))
    print(name, 'added', len(added), 'missing', missing, lam_alef,
          {k: len(v) for k, v in data.items() if isinstance(v, dict)})


def symbols(source):
    options = subset.Options(layout_features=[], notdef_outline=True, hinting=False)
    font = subset.load_font(source, options)
    worker = subset.Subsetter(options)
    worker.populate(unicodes=[
        *range(0x20, 0x7F), *range(0xA0, 0x100), *range(0x370, 0x400),
        *range(0x2010, 0x2030), *range(0x2070, 0x20A0), *range(0x2100, 0x2150),
        *range(0x2150, 0x2190), *range(0x2190, 0x2200), *range(0x2200, 0x2300),
        *range(0x25A0, 0x2600), 0x2713, 0x2717, 0x27F6, 0x27F5,
    ])
    worker.subset(font)
    subset.save_font(font, 'assets/pdf/Symbols.ttf', options)


prepare(sys.argv[1], 'Cairo-400')
prepare(sys.argv[2], 'Cairo-700')
symbols(sys.argv[3])
