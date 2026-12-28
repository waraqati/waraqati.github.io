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


SHADDA = 0x651
ZWJ = '\u200d'
LAM_ALEF = {0x622: 0xFEF5, 0x623: 0xFEF7, 0x625: 0xFEF9, 0x627: 0xFEFB}


def positions(source, cmap):
    """موضع كل علامة على كل شكل حرف كما يضعها HarfBuzz، بوحدات الخط.

    النتيجة: {شكل: [لكل جزء {علامة: [س، ص]}]}، وجدول ثانٍ للحركة فوق الشدّة.
    """
    import uharfbuzz as hb

    face = hb.Face(hb.Blob.from_file_path(source))
    font = hb.Font(face)
    order = TTFont(source).getGlyphOrder()

    def place(text, wanted):
        """إزاحة العلامات المطلوبة عن بداية الحرف، أو None إن استُبدلت."""
        buf = hb.Buffer()
        buf.add_str(text)
        buf.guess_segment_properties()
        hb.shape(font, buf, {'liga': False, 'dlig': False})
        x, out = 0, {}
        for info, pos in zip(buf.glyph_infos, buf.glyph_positions):
            name = order[info.codepoint]
            for cp in wanted:
                if name == cmap.get(cp):
                    out[cp] = [x + pos.x_offset, pos.y_offset]
            x += pos.x_advance
        return out

    single, stacked = {}, {}
    marks = [m for m in MARKS if m in cmap]

    def fill(form, before, after, extra=''):
        plain, over = {}, {}
        for m in marks:
            plain.update(place(before + chr(m) + after, [m]))
            if m != SHADDA:
                both = place(before + chr(SHADDA) + chr(m) + after, [m, SHADDA])
                if len(both) == 2:
                    over[m] = both[m]
        single.setdefault(form, []).append(plain)
        stacked.setdefault(form, []).append(over)

    for letter, forms in FORMS.items():
        if letter not in cmap:
            continue
        c = chr(letter)
        contexts = [('', ''), (ZWJ, ''), ('', ZWJ), (ZWJ, ZWJ)]
        for form, (left, right) in zip(forms, contexts):
            fill(form, left + c, right)
    for alef, form in LAM_ALEF.items():
        for i, left in enumerate(('', ZWJ)):
            fill(form + i, left + '\u0644', chr(alef))
            fill(form + i, left + '\u0644' + chr(alef), '')

    # خطوط تدمج الشدّة والحركة في رسم واحد: نضع الحركة فوق الشدّة بارتفاعها.
    glyphs = TTFont(source)['glyf']
    height = glyphs[cmap[SHADDA]].yMax - glyphs[cmap[SHADDA]].yMin
    return {'single': single, 'stacked': stacked, 'shaddaHeight': height}


def shaped(source, font):
    """شكل كل حرف كما يرسمه HarfBuzz. الشكل المركّب من عدة رسوم (نقاط منفصلة،
    لام ألف) يصير رسماً واحداً جديداً."""
    import uharfbuzz as hb
    from fontTools.pens.ttGlyphPen import TTGlyphPen

    face = hb.Font(hb.Face(hb.Blob.from_file_path(source)))
    order = font.getGlyphOrder()[:]
    glyphs, out = font.getGlyphSet(), {}
    todo = [(form, chr(letter), i) for letter, forms in FORMS.items()
            for i, form in enumerate(forms)]
    todo += [(form + i, '\u0644' + chr(alef), i)
             for alef, form in LAM_ALEF.items() for i in (0, 1)]
    for form, text, i in todo:
        buf = hb.Buffer()
        buf.add_str((ZWJ if i in (1, 3) else '') + text + (ZWJ if i in (2, 3) else ''))
        buf.guess_segment_properties()
        hb.shape(face, buf, {'dlig': False})
        x, parts = 0, []
        for info, pos in zip(buf.glyph_infos, buf.glyph_positions):
            glyph = order[info.codepoint]
            if font['glyf'][glyph].numberOfContours:
                parts.append((glyph, x + pos.x_offset, pos.y_offset))
            x += pos.x_advance
        if len(parts) == 1 and parts[0][1:] == (0, 0) \
                and font['hmtx'][parts[0][0]][0] == x:
            out[form] = parts[0][0]
            continue
        pen = TTGlyphPen(glyphs)
        for glyph, dx, dy in parts:
            pen.addComponent(glyph, (1, 0, 0, 1, dx, dy))
        name = f'form{form:04X}'
        font.setGlyphOrder([*font.getGlyphOrder(), name])
        font['glyf'][name] = pen.glyph()
        font['glyf'][name].recalcBounds(font['glyf'])
        font['hmtx'][name] = (x, font['glyf'][name].xMin)
        out[form] = name
    return out


def prepare(source, name, shape=False):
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
    if shape:
        added = shaped(source, font)
    for table in font['cmap'].tables:
        if table.isUnicode() and table.format != 14:
            table.cmap.update(added)
    cmap = font.getBestCmap()
    missing = [hex(cp) for forms in FORMS.values() for cp in forms if cp not in cmap]
    lam_alef = [hex(cp) for cp in range(0xFEF5, 0xFEFD) if cp not in cmap]
    data = positions(source, cmap)
    data['unitsPerEm'] = font['head'].unitsPerEm
    for tag in ('GSUB', 'GPOS', 'GDEF', 'STAT', 'DSIG'):
        if tag in font:
            del font[tag]
    font.save(f'assets/pdf/{name}.ttf')
    with open(f'assets/pdf/{name}.json', 'w') as out:
        json.dump(data, out, separators=(',', ':'))
    print(name, 'added', len(added), 'missing', missing, lam_alef,
          sum(len(p) for v in data['single'].values() for p in v), sum(len(p) for v in data['stacked'].values() for p in v))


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


if __name__ == '__main__':
    # python3 tool/make_pdf_fonts.py Name=source.ttf ... symbols=DejaVuSans.ttf
    for arg in sys.argv[1:]:
        # «+» بعد الاسم: أشكال الحروف كما يرسمها HarfBuzz (للكوفي والرقعة).
        name, source = arg.split('=', 1)
        if name == 'symbols':
            symbols(source)
        else:
            prepare(source, name.rstrip('+'), shape=name.endswith('+'))
