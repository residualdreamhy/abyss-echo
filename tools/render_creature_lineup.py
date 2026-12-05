"""Create a roster comparison sheet (requires Pillow, Inkscape and a CJK font).
Usage: python tools/render_creature_lineup.py /tmp/lineup.png
"""
from pathlib import Path
from io import BytesIO
import subprocess, sys, os
from PIL import Image,ImageOps,ImageDraw,ImageFont,ImageChops
from build_creature_art import P,svg
labels=['追击者','喷吐者','重甲坦克','盾甲怪','冲撞怪','治疗怪','潜伏者','孵化巢','分裂怪','狙击晶体','干扰虫','固定炮台','扫光虫','孢子花','织线虫','救援猎手','震地甲虫','十字晶巢']
assert len(P)==len(labels)
bg=(13,21,32); dark=(22,35,51); text=(226,239,244)
font=os.environ.get('ABYSS_SHEET_FONT', '/usr/share/fonts/opentype/noto/NotoSansCJK-Regular.ttc')
def F(size):return ImageFont.truetype(font,size,index=int(os.environ.get('ABYSS_SHEET_FONT_INDEX', '2')))
im=Image.new('RGB',(1260,1014),bg); d=ImageDraw.Draw(im)
d.text((42,23),'深渊回响  /  普通怪外形重制',font=F(40),fill=text)
d.text((44,87),'原色模型  /  单色剪影  /  实战大小参照',font=F(22),fill=(134,180,192))
masks=[]; masks_names=[]
for i,(name,(pal,a,b)) in enumerate(P.items()):
    x=38+(i%6)*198; y=155+(i//6)*282
    body=svg(pal,a+b)
    png=subprocess.run(['inkscape','--pipe','--export-type=png','--export-width=160','--export-height=160','--export-filename=-'],input=body.encode(),capture_output=True,check=True)
    art=Image.open(BytesIO(png.stdout)).convert('RGBA')
    alpha=art.getchannel('A')
    masks.append(alpha.point(lambda a: 255 if a>=110 else 0))
    masks_names.append(name)
    d.rounded_rectangle((x,y,x+183,y+260),radius=14,fill=dark,outline=(43,63,78),width=1)
    d.text((x+13,y+10),f'{i+1:02d}',font=F(14),fill=(122,172,185))
    im.paste(art,(x+12,y+20),alpha)
    d.line((x+16,y+167,x+167,y+167),fill=(43,63,78))
    silhouette=alpha.resize((61,61),Image.Resampling.LANCZOS)
    im.paste((159,191,204),(x+19,y+174,x+80,y+235),silhouette)
    scale=45 if name in ['nest','bloom'] else 41
    thumb=art.resize((scale,scale),Image.Resampling.LANCZOS)
    im.paste(thumb,(x+110,y+184),thumb)
    d.text((x+92,y+237),labels[i],font=F(17),fill=text,anchor='mm')
top=[]
for i,a in enumerate(masks):
    for j,b in enumerate(masks[i+1:],i+1):
        overlap=ImageChops.darker(a,b).histogram()[255]
        union=ImageChops.lighter(a,b).histogram()[255]
        top.append((round(overlap/union,3),masks_names[i],masks_names[j]))
print('Highest aligned silhouette IoU:', sorted(top,reverse=True)[:8])
im.save(Path(sys.argv[1]),optimize=True)
