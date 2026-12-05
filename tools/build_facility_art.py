"""Original, hand-authored 2D vector props. No external assets or fonts."""
from pathlib import Path
from colorsys import rgb_to_hls, hls_to_rgb

ROOT = Path(__file__).resolve().parents[1] / "assets" / "facilities"
ROOT.mkdir(parents=True, exist_ok=True)
COLORS = ["#e4ad61", "#efe36e", "#76dfd5", "#69c6f7", "#f89757", "#84bcff",
          "#c49fea", "#75dfca", "#a3da79", "#ac9ef9", "#d8af6f", "#ec84ad"]
D = "#152335"
IRON = "#364d63"
BOLT = "#a7bcc3"
FOOT = "#23374c"

def shift(color, offset):
    color=color.strip("#")
    h,l,s=rgb_to_hls(*[int(color[i:i+2],16)/255 for i in (0,2,4)])
    return "#" + "".join(f"{round(z*255):02x}" for z in hls_to_rgb(h,max(.08,min(.9,l+offset)),s*.82))

class Art:
    def __init__(self, color):
        self.chunks=[]
        self.c=color
        self.hi=shift(color,.15)
        self.low=shift(color,-.27)

    def path(self,p,fill="none",stroke=D,w=2.2, opacity=1):
        self.chunks.append(f'<path d="{p}" fill="{fill}" stroke="{stroke}" stroke-width="{w}" opacity="{opacity}" stroke-linejoin="round" stroke-linecap="round"/>')

    def ell(self,x,y,rx,ry,fill,stroke=D,w=2.0,opacity=1):
        self.chunks.append(f'<ellipse cx="{x}" cy="{y}" rx="{rx}" ry="{ry}" fill="{fill}" stroke="{stroke}" stroke-width="{w}" opacity="{opacity}"/>')

    def rect(self,x,y,w,h,fill,stroke=D,sw=2.2,r=2):
        self.chunks.append(f'<rect x="{x}" y="{y}" width="{w}" height="{h}" rx="{r}" fill="{fill}" stroke="{stroke}" stroke-width="{sw}"/>')

    def box(self,x,y,w,h,fill=None,dep=7,outline=D):
        fill=fill or self.c
        self.rect(x,y,w,h,shift(fill,-.20),outline)
        self.path(f"M{x} {y}l{dep} {-dep*.62}h{w}l{-dep} {dep*.62}z",shift(fill,.09),outline)
        self.path(f"M{x+w} {y}l{dep} {-dep*.62}v{h}l{-dep} {dep*.62}z",shift(fill,-.12),outline)
        if h>10:
            self.path(f"M{x+4} {y+h-4}h{w-8}", "none", shift(fill,-.05), 1)

    def rivets(self,x,y,w):
        for dx in (0,w):
            self.ell(x+dx,y,1.8,1.8,BOLT,"none")

    def stripes(self,x,y,num):
        for i in range(num):
            q=x+i*7
            self.path(f"M{q} {y}l5 -6h3l-5 6z","#ffc96e","none",0)

    def rails(self,l,r,y):
        for z in range(l+4,r,11):
            self.rect(z,y-10,4,21,FOOT,D,1)
        self.path(f"M{l} {y-7}H{r}M{l} {y+7}H{r}", "none", BOLT, 2.1)

    def tank(self,x,y,w,h,color=None):
        color=color or self.c
        self.rect(x,y,w,h,shift(color,-.19),D,2.2,5)
        self.ell(x+w/2,y,w/2,5,shift(color,.13))
        self.path(f"M{x+2} {y+h-5}q{w/2} 6 {w-4} 0M{x+4} {y+6}v{h-13}","none",shift(color,.06),1.2)

    def finish(self):
        return '<svg xmlns="http://www.w3.org/2000/svg" width="144" height="112" viewBox="0 0 144 112">' + "".join(self.chunks)+"</svg>"

def works(a,t):
    c,h=a.c,a.hi
    if t==1: # rail siding with travel crane, hook, ore truck and crates
        a.rails(12,134,83)
        a.box(21,39,14,50,IRON,6); a.box(109,42,12,39,IRON,6)
        a.box(17,28,103,12,c,8); a.stripes(27,38,11)
        a.box(64,35,14,12,IRON,4); a.path("M73 47v15q0 8 7 5l2-4","none",BOLT,3)
        a.box(34,68,44,15,FOOT,8)
        for x in (41,73):a.ell(x,86,4,4,IRON,D)
        a.box(40,61,21,14,c,6); a.box(91,69,16,20,c,6); a.box(111,67,16,15,IRON,5)
        a.ell(116,27,3,3,h,D)
    elif t==2: # ceramic insulators with actual coiled ribs and a backbone
        a.box(21,73,96,15,IRON,10)
        a.box(43,55,59,24,FOOT,7)
        for x,height in ((37,34),(72,24),(108,36)):
            a.rect(x-4,height,8,72-height,IRON)
            for y in range(height+6,69,7):a.ell(x,y,11,3.4,"#9dbbd0",D,1.5)
            a.ell(x,height+1,5,6,c,D)
        a.path("M38 33C49 10 61 9 71 24C81 10 95 12 107 35","none","#ebce6d",2.3)
        a.path("M47 62h11l4-6 8 12 7-8h16","none",h,2.3)
        a.stripes(27,86,10)
        a.ell(113,79,3,3,"#afffc1")
    elif t==3: # rescue sled, actual stretcher mattress, drip stand
        a.rails(24,120,87)
        a.path("M34 73v14m65-14v14m-54-8-11 8m65 0-10-8","none",BOLT,3)
        a.rect(26,43,84,31,IRON,D,2.7,10)
        a.rect(31,46,74,21,"#70a7a9",D,2,7)
        a.rect(34,46,17,19,"#e1f7de",D,2,6)
        a.rect(57,48,42,16,"#367b77","none",0,4)
        a.path("M74 51v10m-6-5h12","none","#e8fdeb",2)
        a.path("M117 78V25q0-7-8-7h-9","none",BOLT,3)
        a.rect(99,20,9,13,c,D,1.5,3); a.path("M103 33q2 8-7 12","none",h,1)
        a.box(83,76,21,12,"#cae0d6",4)
    elif t==4: # pump chamber, curved plumbing, flywheel, liquid gauge
        a.path("M18 73h18V35q0-9 10-9h52q9 0 9 9v36h19","none",D,12)
        a.path("M18 73h18V35q0-9 10-9h52q9 0 9 9v36h19","none","#548fac",8)
        a.tank(48,43,43,44,c)
        a.ell(70,57,19,18,FOOT,D,3); a.ell(70,57,13,13,h,D,2)
        a.path("M69 47v20m-10-10h22","none",D,3)
        a.rect(99,50,18,22,IRON); a.path("M104 67v-10h8","none",h,2)
        for x in (24,120):a.rect(x-5,67,10,12,IRON)
    elif t==5: # foundry furnace, crucible and warm metal, not a cargo crane
        a.rails(13,134,84)
        a.box(28,57,66,27,IRON,8)
        a.path("M35 65V36q0-13 31-15 29 2 29 15v30z","#974749",D,3)
        a.path("M43 58V41q0-10 22-10t22 10v17z","#562936",D,3)
        a.path("M55 52q5-3 6-12 7 4 9 11 8-4 9-2l-3 7H54z","#ffbc65","none")
        a.tank(82,23,12,24,FOOT)
        a.path("M84 57q5 17 16 18","none","#ffd477",4)
        a.ell(107,78,13,5,"#ffc36c")
        a.path("M94 79l5 11h17l4-11","none",IRON,5)
        a.stripes(36,82,7)
    elif t==6: # tracking dish with central receiver
        a.box(54,66,39,15,IRON,8)
        a.path("M65 68l5-25 12 7 7 17z",FOOT,D,3)
        a.path("M29 27q26 44 66 15 11-7 17-24-47 10-83 9z","#42668e",D,3.5)
        a.path("M29 27q44-28 83-9-21 28-83 9z",c,D,2)
        a.path("M64 32l20-17","none",D,3); a.ell(87,12,4,4,h)
        a.path("M104 10q9 0 14 6m-9-12q12 0 20 10","none",h,2.4)
        for x in (38,106):a.box(x,73,13,13,IRON,4)
    elif t==7: # rows of real shelves, file spines and scanning beam
        for x,y in ((25,48),(57,34),(89,45)):
            a.box(x,y+5,23,38,IRON,7)
            for d in (3,9,15):a.rect(x+d,y+12,4,11,a.c if d!=9 else "#dabcaf",D,1,1)
            a.path(f"M{x+2} {y+28}h19","none",BOLT,1.4)
        a.path("M29 29h83m-83 0v15m83-15v13","none",D,7)
        a.path("M38 30l62 54","none",h,2,.66)
        a.box(63,79,17,13,a.c,4)
    elif t==8: # tension bridge deck and suspension cables
        a.path("M17 69l90-21 22 16-90 24z",IRON,D,3)
        for i in range(9):
            x=28+i*9
            a.path(f"M{x} {67-i*2}l22 15","none",BOLT,1.5)
        for x,y in ((27,38),(108,18)):
            a.box(x,y,8,31,c,4)
        a.path("M30 38q27 15 81-20M33 50l7 18m13-17 6 14m19-20 6 13m18-21 5 10","none",h,2.3)
        a.ell(109,46,10,10,FOOT,D); a.ell(109,46,5,5,c)
    elif t==9: # real hydroponic troughs and leafy growth
        for x,y in ((20,46),(49,38),(78,46)):
            a.box(x,y+16,40,22,IRON,7)
            a.path(f"M{x+5} {y+16}h30", "none","#487e61",4)
            for s in (9,20,30):
                xx=x+s
                a.path(f"M{xx} {y+18}v-13q-12-4-10-10 8 1 11 8 3-10 10-11 1 8-9 13v13z",c,"#20433d",1.4)
        a.path("M25 84h82q11 0 11-13","none",BOLT,3)
    elif t==10: # floating ring, anchored pylons, suspended crystal
        a.ell(73,80,37,12,FOOT)
        a.ell(73,76,32,11,IRON)
        for x in (24,111):
            a.box(x,46,12,28,IRON,5); a.ell(x+7,44,6,4,c)
        a.ell(73,47,36,16,"none",h,3.3)
        a.ell(73,59,26,10,"none",c,2.1)
        a.path("M73 20l12 20-11 15-14-14z",h,D,2)
        a.path("M73 20l2 22-1 13","none",c,1.2)
        a.path("M36 47l12 3m53 0 13-4","none",c,2)
    elif t==11: # armored doors and banners that read as an arena gate
        a.path("M25 82V43l16-19h61l17 20v37z",IRON,D,3.5)
        a.path("M38 80V47l13-12h41l13 13v32z","#253244",D,2.7)
        a.path("M47 77V49l8-8h11v36m9 0V41h10l9 9v27","none",c,3.7)
        for x in (28,102):a.path(f"M{x} 33h14v29l-7-5-7 5z",a.low,D,2)
        a.stripes(46,82,8)
    else: # elevated organic core, clamps and cooling tubes
        a.ell(72,78,45,13,FOOT,D,3)
        a.ell(72,73,39,13,IRON)
        a.path("M29 68 40 44 54 48m60 20-10-24-15 4","none",h,4)
        a.path("M72 26c11-15 30 2 26 15-3 13-16 22-25 31-8-10-22-16-27-30-5-11 11-28 26-16z",c,D,3)
        a.path("M47 45h13l7-11 8 20 6-10h17","none","#fff0e6",2.5)
        for x in (35,105):a.tank(x,55,9,27,FOOT)

def supply(a,t):
    c,h=a.c,a.hi
    if t==3:
        a.rect(28,42,88,34,IRON,D,3,10)
        a.rect(34,46,76,23,"#a3d5ce",D,2,8)
        a.rect(40,50,16,14,"#eef9db",D,1.5,5)
        a.path("M76 49v16m-8-8h16M36 77v9m72-9v9","none","#faffde",2.8)
        a.box(91,70,25,13,"#417a75",5)
    elif t in (4,9,12):
        for x in (39,71):a.tank(x,42,21,36,c if x==39 else IRON)
        a.path("M39 79v7h60V67h19","none",D,7)
        a.path("M39 79v7h60V67h19","none",h,3)
        a.box(96,53,17,13,c,5)
    elif t in (2,6,7,10):
        a.box(29,50,63,29,IRON,10)
        for x in (41,60,79):a.rect(x,57,8,13,c,D,1.4,1)
        a.path("M97 75V40l12-13","none",h,3)
        a.ell(111,26,5,5,c)
        a.box(102,64,18,16,FOOT,5)
    else:
        a.rails(17,124,79)
        a.box(29,59,63,20,IRON,10)
        a.box(38,42,22,21,c,6); a.box(62,46,24,17,shift(c,-.06),6)
        a.box(101,67,20,17,c,6)
        a.stripes(43,62,5)

def timing(a,t):
    c,h=a.c,a.hi
    if t in (6,10,12):
        a.ell(73,78,36,11,FOOT,D,3)
        a.path("M44 70V52q0-20 29-20t29 20v18z",IRON,D,3)
        a.ell(73,47,18,12,c,D)
        a.path("M73 39v17m-9-7h18","none","#edf8f6",2.6)
        a.path("M37 71l-8-19m76 19 7-19","none",h,3)
    elif t in (1,4,5,8):
        a.box(27,53,62,25,IRON,9)
        a.ell(50,51,17,17,FOOT,D,3)
        a.ell(50,51,12,12,h,D,2)
        a.path("M43 53l9-7 5 6","none",D,2)
        a.path("M81 62h17v-25h13","none",c,4)
        a.box(103,42,14,32,IRON,4)
        a.stripes(31,76,6)
    else:
        a.box(37,42,61,35,IRON,8)
        a.rect(43,47,32,14,FOOT,D,2,3)
        a.path("M47 54h5l4-5 6 9 4-4h5","none",h,2)
        for x in (47,56,65):a.ell(x,67,2.3,2.3,BOLT)
        a.rect(83,49,7,19,c,D,1.2,2)
        a.path("M105 79h12v-25","none",h,3)
    # Separate vertical status tower (actual red/green in gameplay).
    a.rect(116,36,10,35,IRON,D,2,4)
    a.ell(121,45,3,3,"#83554c"); a.ell(121,58,3,3,"#567963")

def returns(a,t):
    c,h=a.c,a.hi
    a.path("M26 72l47-22 45 21-45 20z",FOOT,D,2.8)
    a.path("M36 72l37-14 34 13-34 15z",a.low,c,2)
    if t in (1,5,8):
        for x,y in ((29,35),(105,34)):a.box(x,y,11,40,IRON,5)
        a.box(26,27,93,10,c,7)
        a.path("M54 37v18m36-18v18","none",BOLT,2.5)
        a.path("M48 55h50l-7 17H56z",IRON,D,3); a.stripes(58,69,5)
    elif t in (2,6,10,12):
        for x in (34,104):a.tank(x,41,10,32,IRON)
        a.path("M39 43q33-38 70 0","none",c,5)
        a.path("M48 43q25-24 52 0","none",h,2)
        a.path("M57 68l16-13 16 13-16 10z","none",h,2.5)
    else:
        a.path("M30 75V45l11-18h65l12 18v30h-12V48l-6-9H47l-6 9v27z",IRON,D,3)
        a.path("M46 60V47l6-6h42l6 6v13","none",c,3)
        a.path("M61 68l12 7 13-7m-25-8 12 7 13-7","none",h,2)

for t,color in enumerate(COLORS,1):
    for role,paint in enumerate((supply,works,timing,returns)):
        a=Art(color)
        a.ell(72,86,62,16,"#0a1119","none",0,.64)
        a.ell(72,83,49,12,"#141f2c","none",0,.85)
        paint(a,t)
        (ROOT/f"f{t:02}_{role}.svg").write_text(a.finish(),encoding="utf-8")
