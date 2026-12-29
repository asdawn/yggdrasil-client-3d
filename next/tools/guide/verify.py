"""Inspect text and links, then rasterize each print page for visual QA."""
from pathlib import Path
from pypdf import PdfReader
import pypdfium2 as pdfium
import json, csv,zipfile
ROOT=Path(__file__).resolve().parents[2]
DOC=ROOT/'doc'
SRC=DOC/'guide/Reliquia-Guide.pdf'
OUT=ROOT.parent/'.cache/guide'
OUT.mkdir(exist_ok=True,parents=True)
pdf=PdfReader(SRC)
assert len(pdf.pages)==31
text=[page.extract_text() for page in pdf.pages]
assert all(len(s.strip())>36 for s in text)
assert all(x in ''.join(text).replace(" ","").replace("\n","") for x in ('经验','狄翁','月弧','祭司','阿戈','孔','狮门','荆棘林地','凝霜'))
print('PDF',len(pdf.pages),'pages',sum(map(len,text)),'characters')
print('contents links',len(pdf.pages[1].get('/Annots',[])))
cast=json.loads((ROOT/'tools/teaser/cast.json').read_text(encoding='utf8'))
assert len({r[0] for g in cast for r in g[-1]})==39
with zipfile.ZipFile(DOC/'cast/Reliquia-Cast.zip') as file:
    assert len(file.namelist())==44 and file.testzip() is None
d=pdfium.PdfDocument(SRC)
for i,page in enumerate(d,1):
    page.render(scale=.43).to_pil().save(OUT/f'page{i:02}.png')
    if i in (1,2,6,7,13,15,16,17,23,27,31):
        page.render(scale=1.25).to_pil().save(OUT/f'large{i:02}.png')
print('Rasterized',len(d))
