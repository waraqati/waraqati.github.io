#!/usr/bin/env python3
"""يقتطع من STIX Two Math ما تحتاجه المعادلات، ويضع الحروف المائلة في U+E000.

الاستعمال: python3 tool/make_math_font.py STIXTwoMath-Regular.ttf
"""
import sys

from fontTools import subset
from fontTools.ttLib import TTFont

font = TTFont(sys.argv[1])
cmap = font.getBestCmap()
# A-Z ثم a-z مائلة. حرف h المائل له موضع خاص في يونيكود.
italic = [0x1D434 + i for i in range(26)] + [0x1D44E + i for i in range(26)]
italic[26 + 7] = 0x210E
private = {0xE000 + i: cmap[cp] for i, cp in enumerate(italic)}
for table in font['cmap'].tables:
    if table.isUnicode() and table.format != 14:
        table.cmap.update(private)
symbols = (
    '+−×÷±∓·⋅=≠≈≡≅∼<>≤≥∞%∝∠°⊥∥△□∈∉⊂⊆⊃⊇∪∩∅∀∃∴∵∧∨¬⊕→←↔⇒⇔⇌↑↓∑∏∫∬∮∂∇′″√∛∜'
    'ℝℕℤℚ…⋯ƒℓΔ½¼¾«»•†‰'
)
options = subset.Options(layout_features=[], hinting=False, notdef_outline=True)
options.drop_tables += ['MATH', 'GSUB', 'GPOS', 'GDEF', 'DSIG']
worker = subset.Subsetter(options)
worker.populate(unicodes=[
    *range(0x20, 0x7F), *range(0xA0, 0x100), *range(0x391, 0x3CA),
    *range(0x660, 0x66D), *private, *map(ord, symbols),
])
worker.subset(font)
for record in font['name'].names:
    if record.nameID in (1, 4, 16):
        record.string = 'Waraqati Math'
    elif record.nameID == 6:
        record.string = 'WaraqatiMath'
font.save('assets/math/WaraqatiMath.ttf')
have = font.getBestCmap()
print('glyphs', len(have), 'missing', [c for c in symbols if ord(c) not in have])
