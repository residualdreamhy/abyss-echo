"""Build visual contact sheets from actual Godot captures, without resampling.
python tools/character_art_report.py /tmp/ab-art-raw /tmp/ab-art-report
The .png files must be captured by tools/native_art_audit.tscn.
"""
from itertools import combinations
from pathlib import Path
import csv
import random
import sys
from PIL import Image, ImageDraw, ImageFont, ImageOps
import numpy as np

CELL, COLS = 144, 10
NORMAL = ["追击者","喷吐者","重甲坦克","盾甲怪","冲撞怪","治疗怪","潜伏者","孵化巢","分裂怪",
          "狙击晶体","干扰虫","固定炮台","扫光虫","孢子花","织线虫","救援猎手","震地甲虫","十字晶巢"]
BOSSES = ["F01 掘岩巨甲","F02 扇射核","F02 抛射核","F03 裂隙守望者","F04 潮阀巨鳗","F05 锻炉执事",
          "F06 拟声者","F07 巡检镜卫","F08 钢索猎手","F09 霜冠母体","F10 引力织匠","F11 回响裁决者","F12 深渊之心"]
CREW = ["中继 · 弧","中继 · 双环","中继 · 三叉","勘探者 · 手枪","勘探者 · 霰弹","工程师","医护"]
PHASE = ["初段 · 70% 及以上","中段 · 35%–70%","末段 · 低于 35%"]
INK = "#d8eef5"
MUTED = "#96b5c9"
BG = "#0c1725"
PANEL = "#132538"
FRAME = "#324f65"
ACCENT = "#84e7db"
FONT = "/usr/share/fonts/opentype/noto/NotoSansCJK-Regular.ttc"

src, dest = Path(sys.argv[1]), Path(sys.argv[2])
dest.mkdir(parents=True, exist_ok=True)

def font(size):
    return ImageFont.truetype(FONT,size,index=2)

def split(factor):
    file = Image.open(src/f"native-{factor}x.png").convert("RGBA")
    s = CELL*factor
    assert file.size == (s*COLS,s*9), file.size
    return [file.crop((i%COLS*s,i//COLS*s,(i%COLS+1)*s,(i//COLS+1)*s)) for i in range(82)]

def mono(sprite):
    gray = ImageOps.grayscale(sprite.convert("RGB")).convert("RGBA")
    gray.putalpha(sprite.getchannel("A"))
    return gray

def write_sheet(filename, heading, subhead, sprites, groups, factor, columns):
    s = CELL*factor
    maxcells = max(len(g[1]) for g in groups)
    wide, tall = maxcells*s+20, s+83
    rows = (len(groups)+columns-1)//columns
    im = Image.new("RGB",(32 + columns*(wide+12),108 + rows*(tall+12)),BG)
    d = ImageDraw.Draw(im)
    d.text((29,17),heading,font=font(33),fill=INK)
    d.text((31,69),subhead,font=font(17),fill=ACCENT)
    for i,(name,items) in enumerate(groups):
        x,y = 26+(i%columns)*(wide+12),101+(i//columns)*(tall+12)
        d.rounded_rectangle((x,y,x+wide,y+tall),radius=12,fill=PANEL,outline=FRAME,width=1)
        d.text((x+12,y+7),name,font=font(19),fill=INK)
        for j,(index,capt,gray) in enumerate(items):
            px,py=x+10+j*s,y+36
            d.rectangle((px,py,px+s-1,py+s-1),fill=BG)
            asset=mono(sprites[index]) if gray else sprites[index]
            im.paste(asset,(px,py),asset)
            d.text((px+s/2,py+s+6),capt,font=font(14),fill=MUTED,anchor="mt")
    im.save(dest/filename,optimize=True)

sprites3 = None
for factor in [1,3]:
    imgs=split(factor)
    if factor==3: sprites3=imgs
    normal = [(name,[(i,"待机原色",False),(i,"同帧灰阶",True)] if factor==1 else
               [(i,"待机",False),(i+18,"动作峰值",False)]) for i,name in enumerate(NORMAL)]
    boss = [(name,[(36+i*3+j,PHASE[j],False) for j in range(3)]) for i,name in enumerate(BOSSES)]
    crew = [(name,[(75+i,"原色",False),(75+i,"灰阶",True)] if factor==1 else [(75+i,"原色",False)])
            for i,name in enumerate(CREW)]
    write_sheet(f"普通怪-{factor}x.png","普通怪 · 18 种",f"Godot 实机绘制 · {factor}× · 保留像素大小",imgs,normal,factor,5 if factor==1 else 2)
    write_sheet(f"首领阶段-{factor}x.png","首领 · 三阶段结构变化",f"Godot 实机绘制 · {factor}× · 法线朝右 · 同一帧时刻",imgs,boss,factor,3 if factor==1 else 2)
    write_sheet(f"玩家队友与中继-{factor}x.png","勘探装备 · 支援角色 · 中继",
                f"Godot 实机绘制 · {factor}× · 原始画法和色彩",imgs,crew,factor,4 if factor==1 else 3)

# An anonymized native-pixel test and answer key; neither is a claim that
# human participants were recruited or that recognition rates were measured.
blind_rng = random.Random(39107)
blind_normal = list(range(len(NORMAL)))
blind_boss = list(range(len(BOSSES)))
blind_rng.shuffle(blind_normal)
blind_rng.shuffle(blind_boss)
original_pixels = split(1)
for name, indices, offset, step in [("普通怪",blind_normal,0,1),("首领与双生变体",blind_boss,36,3)]:
    groups = [(f"样本 {i+1:02d}",[(offset+step*index,"",True)]) for i,index in enumerate(indices)]
    write_sheet(f"盲测-{name}.png",f"灰阶剪影盲测 · {name}","1× 原样 · 不看名字 · 请记录自己能认出的样本号",original_pixels,groups,1,6)
with (dest/"盲测答案.md").open("w",encoding="utf-8") as f:
    f.write("# 角色轮廓盲测答案"+chr(10)*2+"先记下每个编号的答案再核对。本包未采集真人识别率。"+chr(10)*2)
    for group,indices,roster in [("普通怪",blind_normal,NORMAL),("首领与双生变体",blind_boss,BOSSES)]:
        f.write(f"## {group}"+chr(10)*2)
        for i,index in enumerate(indices):
            f.write(f"- {i+1:02d}：{roster[index]}"+chr(10))
        f.write(chr(10))
assert sprites3 is not None
masks = [np.asarray(im)[:,:,3]>=110 for im in sprites3]
assert all(mask.any() for mask in masks),[i for i,m in enumerate(masks) if not m.any()]
def radius(mask):
    y,x=np.nonzero(mask)
    c=(mask.shape[0]-1)*.5
    return float(np.hypot(y-c,x-c).max()/3)
def iou(a,b):
    return float(np.count_nonzero(a&b)/np.count_nonzero(a|b))

metrics = []
for i,name in enumerate(BOSSES):
    a,b,c = [radius(masks[36+i*3+j]) for j in range(3)]
    bins = [np.asarray(sprites3[36+i*3+j]).tobytes() for j in range(3)]
    metrics.append((name,a,b,c,b/a-1,c/b-1,len(set(bins))==3))
overlap = [(f"扇射核 / 钢索猎手 · {j+1}",iou(masks[39+j],masks[60+j])) for j in range(3)]
overlap += [(f"抛射核 / 钢索猎手 · {j+1}",iou(masks[42+j],masks[60+j])) for j in range(3)]
normal = sorted([(iou(masks[i],masks[j]),NORMAL[i],NORMAL[j]) for i,j in combinations(range(18),2)],reverse=True)
with (dest/"实机像素指标.csv").open("w",newline="",encoding="utf-8-sig") as f:
    w=csv.writer(f)
    w.writerow(["首领","初段半径 px","中段半径 px","末段半径 px","第 1 次增长","第 2 次增长","三帧不同"])
    for name,a,b,c,d,e,diff in metrics:
        w.writerow([name,f"{a:.2f}",f"{b:.2f}",f"{c:.2f}",f"{d:.2%}",f"{e:.2%}",diff])
    w.writerow([])
    w.writerow(["指定首领组合","同向中心对齐 IoU"])
    for label,value in overlap: w.writerow([label,f"{value:.3f}"])
    w.writerow([])
    w.writerow(["普通怪 A","普通怪 B","同向中心对齐 IoU"])
    for value,a,b in normal: w.writerow([a,b,f"{value:.3f}"])

print("PHASE SIZE:",[(name,round(d*100,1),round(e*100,1)) for name,_,_,_,d,e,_ in metrics])
print("PHASE NONIDENTICAL:",sum(m[-1] for m in metrics),"/",len(metrics))
print("SELECTED PAIR:",[(label,round(v,3)) for label,v in overlap])
print("NATIVE NORMAL:",sum(v<.35 for v,_,_ in normal),"/",len(normal),"worst",normal[0])
assert all(d >= .12 and e >= .12 and different for _,_,_,_,d,e,different in metrics), "boss art phase size gate"
assert all(value < .30 for _,value in overlap), "F02/F08 focused silhouette gate"
if "--strict-silhouette" in sys.argv[3:]:
    assert all(value < .35 for value,_,_ in normal), "all ordinary silhouettes below 0.35"

