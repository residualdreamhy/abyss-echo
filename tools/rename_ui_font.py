"""Give the modified OFL subset a distinct internal family and PostScript name.
Run after subsetting NotoSansCJK-Regular.ttc (SC face, font number 2).
"""
from pathlib import Path
from fontTools.ttLib import TTFont

path = Path(__file__).resolve().parents[1] / 'assets' / 'AbyssUI.otf'
font = TTFont(path)
family = 'Abyss UI'
postscript = 'AbyssUI-Regular'
names = font['name']
replacements = {1: family, 2: 'Regular', 3: 'AbyssUI-Regular;2.004;subset',
                4: family + ' Regular', 6: postscript, 16: family, 17: 'Regular',
                18: family + ' Regular', 20: postscript, 21: family, 22: 'Regular',
                25: 'AbyssUI'}
for record in names.names:
    if record.nameID in replacements:
        names.setName(replacements[record.nameID], record.nameID, record.platformID, record.platEncID, record.langID)
for key, value in [(13, 'SIL Open Font License, Version 1.1'), (14, 'https://openfontlicense.org/')]:
    names.setName(value, key, 3, 1, 0x409)
cff = font['CFF '].cff
cff.fontNames[0] = postscript
top = cff.topDictIndex[0]
top.FullName = family + ' Regular'
top.FamilyName = family
font.save(path)
