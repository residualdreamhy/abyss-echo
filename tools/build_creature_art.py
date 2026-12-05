"""Regenerate original layered enemy SVGs. Python 3 standard library only.
Coordinates point right, center = (0, 0). 'F' paints armor; 'A' marks action
hardware or organs. Keep silhouettes readable before judging palette.
"""
from pathlib import Path
P = {}

def shape(d, f="F", s="I", w=1.5):
    return f'<path d="{d}" fill="{f}" stroke="{s}" stroke-width="{w}" stroke-linecap="round" stroke-linejoin="round"/>'

def ring(x, y, r, f="A", s="I", w=1.3):
    return f'<circle cx="{x}" cy="{y}" r="{r}" fill="{f}" stroke="{s}" stroke-width="{w}"/>'

def trace(d, c="L", w=1.2):
    return shape(d, "none", c, w)

def pair(markup):
    return markup + f'<g transform="scale(1,-1)">{markup}</g>'

def entry(name, palette, limbs, body):
    P[name] = (palette.split(), limbs, body)

# Keep visual mass near the physical origin; outward rig geometry is anatomy
# and wind-up equipment, not an expanded hit box.
entry("chaser","#ff8481 #8d2f53 #ffc6a0",
    pair(shape("M-14 -3 -22 -14 -29 -13 -23 -7 -16 -1Z","D")+
         shape("M-8 -5 -12 -19 -7 -24 -4 -22 -7 -17 -3 -4Z")+
         shape("M2 -4 5 -15 11 -20 15 -17 9 -13 6 -4Z")+
         shape("M9 -5 19 -10 28 -6 23 -4 17 -5 12 -1Z","A")),
    shape("M-19 0Q-17 -9 -10 -9L-3 -5 -3 5 -10 9Q-17 9 -19 0Z")+
    shape("M-2 -6 7 -8 15 -4 17 0 15 4 7 8 -2 6Z")+
    pair(ring(10,3.1,2.45)))

entry("shooter","#e5acee #634679 #ffe0fa",
    shape("M-16 1Q-28 6 -28 15Q-26 24 -15 23L-7 16 -15 17Q-21 13 -11 8Z","D")+
    shape("M-18 -9 -28 -16 -29 -22 -18 -20 -12 -16Z","D"),
    shape("M-25 -7Q-28 -18 -19 -23Q-6 -26 1 -18Q7 -9 2 -3L-1 3Q-6 10 -14 6Q-22 2 -25 -7Z")+
    shape("M-8 -4Q4 -8 13 -3L19 -3 17 5 5 5 -4 9Z","D")+
    shape("M12 -3 23 -12 28 -10 30 -1 29 8 24 12 12 5Z","A")+
    shape("M23 -8 28 -7 29 0 28 6 23 8 24 0Z","D")+
    ring(-10,-12,3)+ring(26,0,1.7,"A","none",0))

entry("tank","#ffbd85 #743f2e #ffe5ae",
    pair(shape("M-19 -11 -24 -23 -20 -27 -12 -20 -9 -11Z","D")+
         shape("M-6 -11 -6 -24 1 -26 8 -20 7 -11Z","D")+
         shape("M11 -10 17 -20 25 -21 30 -15 26 -8 16 -5Z")+
         shape("M21 -16 27 -16 28 -12 23 -10Z","A")),
    shape("M-27 -8Q-26 -22 -15 -24L-3 -23Q11 -18 15 -9L17 0 15 9Q11 18 -3 23L-15 24Q-26 22 -27 8Z")+
    shape("M-23 -17 -15 -19 -12 -5 -13 6 -16 19 -23 17 -19 6 -19 -5Z","D","none",0)+
    trace("M-8 -18 -5 -7 -5 7 -8 18","A",2.3)+
    shape("M13 -7 22 -7 28 -3 28 3 22 7 13 7Z","D")+
    shape("M19 0 23 -3 26 0 23 3Z","A","none",0))

entry("shield","#88cbd2 #355b79 #d3ffef",
    pair(shape("M-12 -3 -23 -11 -26 -10 -22 -3 -14 2Z","D")+
         shape("M-1 -4 10 -10 15 -8 10 -3 0 2Z","D")),
    shape("M-23 0 -15 -7 -4 -8 9 -4 14 0 9 4 -4 8 -15 7Z")+
    shape("M12 -27 21 -26 27 -20 30 -10 30 10 27 20 21 26 12 27 17 15 19 0 17 -15Z")+
    pair(shape("M19 -23 25 -17 27 -8 22 -9 20 -15Z","D"))+
    trace("M23 -19Q30 0 23 19","A",2.4)+ring(11,-2,2.4))

entry("charger","#efd189 #8f502e #fff6b7",
    pair(shape("M-17 -3 -29 -11 -27 -21 -22 -23 -20 -14 -11 -5Z","D")+
         shape("M-10 -5 -8 -13 -1 -15 9 -12 11 -6 3 -3Z")+
         shape("M-26 -11 -25 -17 -23 -16 -22 -11Z","A","none",0)),
    shape("M-20 -2 -13 -7 1 -9 11 -7 15 -6 15 6 11 7 1 9 -13 7 -20 2Z")+
    shape("M10 -9 19 -12 27 -11 30 -7 30 7 27 11 19 12 10 9 13 0Z","A")+
    trace("M19 -7H27 M19 7H27","D",2.6)+
    pair(ring(8,-4,2.1,"D","none",0)))

entry("mender","#9be6a1 #2a7059 #ecffd7",
    pair(shape("M-11 -4Q-21 -17 -14 -22Q-7 -22 -6 -10L-2 -6Z")+
         shape("M-4 -6Q-11 -22 -4 -24Q4 -23 2 -14L2 -6Z")+
         shape("M4 -6Q7 -21 13 -19Q19 -17 11 -10L7 -5Z","D")),
    shape("M-25 -2 -15 -5Q-9 -10 -2 -9Q8 -10 14 -5Q24 -5 23 0Q24 5 14 5Q8 10 -2 9Q-9 10 -15 5Z","D")+
    shape("M-15 0Q-9 -7 0 -7Q8 -7 13 0Q8 7 0 7Q-9 7 -15 0Z")+
    shape("M-5 -6H-1V-2H4V2H-1V6H-5V2H-9V-2H-5Z","A","none",0)+ring(17,0,2.6))

entry("lurker","#c393e8 #573564 #ffe0f9",
    shape("M-18 10Q-31 3 -29 -10Q-27 -25 -13 -28L-6 -24Q-17 -25 -20 -13Q-23 -4 -11 0L-3 10Z")+
    shape("M-16 -25 -7 -29 -2 -22 -11 -21Z","A")+
    shape("M1 4 13 7 21 4 25 9 18 15 4 13Z","D"),
    shape("M-22 9Q-20 1 -9 -1L8 -6 18 -5 27 0 20 10 12 15 1 19 -14 17Z")+
    shape("M2 -3 6 -15 12 -16 14 -10 23 -8 27 0 18 7 6 6Z","D")+
    ring(12,-5,2.3)+ring(20,0,2.4))

entry("nest","#ed91ad #743352 #ffe3d9",
    shape("M-14 -5 -21 -13 -19 -24 -9 -29 0 -25 -2 -19 -9 -23 -14 -19 -12 -10 -6 -5Z","D")+
    shape("M4 -8 8 -18 19 -26 27 -21 29 -11 24 -7 21 -17 16 -17 10 -7Z","D")+
    shape("M-8 4 -17 9 -25 19 -29 25 -23 28 -16 25 -13 18 -5 14 -2 8Z","D")+
    shape("M3 5 8 13 11 26 22 29 29 23 26 17 20 22 16 19 15 11 11 5Z","D")+
    trace("M-17 -18 -17 -23 -11 -26 M16 -20 23 -22 26 -16 M-18 18 -23 24 -20 25 M15 23 21 26 26 22","L",2.3),
    shape("M-17 -3 -12 -10 0 -13 13 -9 19 -3 18 4 11 11 0 10 -6 15 -10 8 -16 6Z")+
    shape("M-12 -4 -7 -9 4 -9 11 -4 12 2 6 7 -6 7 -11 3Z","D")+
    ring(-6,-2,3.2)+ring(0,3,2.6)+ring(5,-4,2.8)+shape("M11 -5 18 -7 26 -5 16 -1 23 4 16 7 11 4Z","A"))

entry("split","#f6c078 #8a4e41 #ffe1c2",
    pair(shape("M-14 -3 -23 -16 -19 -22 -13 -14 -8 -12 -4 -5Z","D")+
         shape("M5 -5 12 -15 24 -14 28 -9 19 -8 11 -3Z","D")),
    shape("M-28 -4 -23 -12 -15 -17 -6 -16 -1 -8 -7 -3 -2 3 -6 13 -14 20 -24 14 -28 5Z")+
    shape("M0 -6 5 -12 11 -17 21 -17 28 -8 29 2 24 11 18 15 8 13 2 7 4 1Z")+
    shape("M-5 -14 -1 -7 4 -8 0 -2 5 2 -2 6 -5 15 -6 6 -3 2 -8 -3 -2 -8Z","A","none",0)+
    shape("M-20 -9 -14 -12 -8 -7 -13 -2 -20 -4Z","D")+ring(16,0,3.2))

entry("sniper","#eaa0bc #413a63 #ffeec5",
    shape("M-8 -5 -10 -17 -4 -28 5 -30 12 -24 6 -17 1 -18 0 -5Z","D")+
    shape("M-10 4 -9 18 -2 29 8 29 15 22 7 16 2 20 -1 14 -1 5Z","D")+
    shape("M-6 -20 -2 -26 4 -26 7 -23 4 -20Z","A","none",0)+
    shape("M-3 21 3 25 7 24 10 22 6 21 2 23Z","A","none",0),
    shape("M-15 0 -10 -13 -2 -13 4 -5 4 5 -3 12 -10 9Z")+
    shape("M-15 0 -9 -5 -3 3 -10 9Z","D")+
    shape("M-10 -13 -9 -5 -1 -4 -2 -13Z","A","none",0)+
    shape("M-4 -3 9 -5 30 -1 30 1 9 3 -4 4Z","D")+
    trace("M2 0 29 0","A",2.3)+ring(-6,0,2.5))

entry("jammer","#b6b3ff #45477b #e3fdff",
    shape("M-12 -3 -21 -16 -21 -24 -16 -27 -12 -24 -14 -18 -8 -5Z")+
    shape("M-2 -5 -5 -17 1 -28 7 -27 9 -23 3 -20 2 -5Z")+
    ring(-17,-25,2.45)+ring(5,-26,2.45)+
    shape("M-12 4 -19 12 -22 23 -17 25 -11 16 -7 6Z","D"),
    shape("M-19 0 -14 -8 -1 -9 12 -4 13 5 3 11 -12 9Z")+
    shape("M6 -17Q24 -15 28 -3L26 10 20 19Q15 7 8 3L13 -5Z")+
    shape("M13 -11Q23 -7 24 0L21 11Q18 0 13 -11Z","D")+
    trace("M14 -7Q22 -2 23 6","A",2.4)+ring(-9,1,3.0))

entry("turret","#a2d9ec #446177 #ceffff",
    pair(shape("M-11 -8 -17 -13 -22 -21 -24 -22 -29 -16 -26 -11 -17 -5Z","D")+
         shape("M2 -8 5 -18 10 -25 16 -22 15 -15 11 -7Z","D")+
         trace("M-24 -16 -20 -13 M10 -22 10 -16","L",2.5)),
    shape("M-16 -7 -9 -13 4 -13 11 -8 17 -8 18 -6 28 -6 28 -2 16 -2 16 2 28 2 28 6 18 6 17 8 11 8 4 13 -9 13 -16 7Z")+
    shape("M-14 -5 -6 -8 5 -5 8 0 5 5 -6 8 -14 5Z","D")+
    trace("M18 -5H27 M18 5H27","A",1.8)+ring(-6,0,3.3))

entry("sweeper","#ff978e #80395d #fff1d3",
    shape("M-15 -3 -24 -12 -29 -11 -27 -2 -20 5 -12 6Z","D")+
    pair(shape("M-10 -8 -3 -23 8 -27 16 -22 12 -17 4 -17 -3 -9Z","D")),
    shape("M-14 -11Q1 -24 18 -17Q30 -13 30 -4Q26 -1 23 -5Q21 -10 15 -11Q9 -12 6 -8Q4 -2 8 3Q12 8 19 9L15 17Q2 20 -12 14L-6 7Q-14 3 -14 -11Z")+
    shape("M-18 0 -12 -7 -5 -8 3 -3 6 2 -1 8 -11 8Z","D")+
    ring(-8,1,3.8)+trace("M9 -18Q23 -18 29 -6","A",2.6))

entry("bloom","#d2adff #68376f #ffe3fa",
    shape("M-7 -5 -15 -10 -24 -25 -28 -20 -25 -12 -20 -9 -22 -3 -30 4 -27 10 -16 6 -9 4Z","D")+
    shape("M-8 2 -14 9 -17 24 -21 27 -22 21 -18 9 -24 11 -27 16 -31 14 -28 8 -21 4Z")+
    pair(shape("M2 -4Q-2 -20 4 -26Q12 -28 14 -18L12 -10Q23 -26 29 -19Q33 -13 26 -7L17 -4Z")+
         shape("M13 -5Q30 -13 31 -6Q34 0 28 3L16 2Z")),
    shape("M-22 2 -12 -6 -2 -7 5 -13 16 -15 24 -10 28 0 23 9 16 14 5 14 -3 8 -13 6Z","D")+
    shape("M-6 1 -1 -7 8 -10 16 -9 23 -4 23 3 15 9 7 10 0 7Z")+
    ring(4,0,2.7)+ring(13,-4,2.8)+ring(14,4,2.6))

entry("weaver","#ffc785 #6d537b #fff2b8",
    pair(shape("M-16 -3 -27 -13 -30 -21 -25 -24 -20 -15 -10 -5Z","D")+
         shape("M-8 -5 -12 -21 -8 -29 -3 -28 -6 -20 -2 -6Z")+
         shape("M1 -6 3 -22 9 -29 13 -26 10 -19 8 -5Z")+
         shape("M8 -4 13 -14 23 -21 28 -17 19 -13 15 -4Z","D")+
         shape("M11 -3 23 -10 29 -8 26 -4 16 0Z","A")),
    shape("M-24 0Q-21 -9 -13 -11L-4 -7 -1 -3 1 3 -6 8 -13 11Q-21 9 -24 0Z")+
    shape("M-4 0 1 -7 9 -8 17 -4 19 0 17 4 9 8 1 7Z","D")+
    ring(14,0,3)+trace("M-19 0 -15 -4 -11 0 -7 -4","A",2))

entry("escort_hunter","#a5def4 #315d79 #fae9af",
    pair(shape("M6 -3 -3 -14 -14 -24 -28 -29 -26 -19 -19 -16 -19 -9 -12 -10 -5 -2Z")+
         shape("M-25 -25 -20 -22 -10 -13 -16 -13 -21 -17Z","D")+
         trace("M-24 -24 -8 -10","A",2)),
    shape("M-30 0 -20 -5 -12 -3 -7 -5 4 -10 12 -6 20 -8 27 -5 28 0 27 5 20 8 12 6 4 10 -7 5 -12 3 -20 5Z")+
    shape("M3 0 12 -5 21 -5 27 -1 27 1 21 5 12 5Z","D")+
    pair(shape("M14 -1 18 -5 24 -2 19 0Z","A","none",0)))

entry("quake_beetle","#f5aa69 #854253 #fff4c3",
    pair(shape("M-14 -5 -23 -9 -26 -16 -22 -19 -19 -12 -9 -8Z","D")+
         shape("M-5 -4 2 -9 1 -19 7 -26 14 -29 22 -27 26 -22 24 -16 18 -12 18 -18 15 -20 11 -17 13 -12 9 -6 4 -3Z")+
         shape("M10 -24 15 -27 22 -24 22 -20 18 -22 13 -21Z","A")),
    shape("M-25 0 -21 -8 -14 -10 -6 -9 2 -5 9 -6 17 -5 21 0 17 5 9 6 2 5 -6 9 -14 10 -21 8Z")+
    shape("M-19 -3 -13 -7 -6 -5 0 0 -6 5 -13 7 -19 3Z","D")+
    trace("M-18 0 -13 -3 -9 1 -5 -1","A",2.1)+ring(15,0,2.8))

entry("cross_crystal","#83ede2 #315b82 #e2fff7",
    shape("M-28 0 -22 -5 -12 -5 -8 -8 -6 -14 -6 -22 0 -30 6 -22 6 -14 8 -8 13 -5 22 -6 30 0 22 6 13 5 8 8 6 14 6 22 0 30 -6 22 -6 14 -8 8 -12 5 -22 5Z")+
    trace("M-23 0H25 M0 -24V24","A",2.4)+
    shape("M-13 -9 -10 -14 -7 -11 -10 -7Z M12 -13 16 -11 13 -7 10 -9Z M-13 10 -10 7 -7 11 -10 14Z M11 9 14 7 17 11 13 15Z","D"),
    shape("M-10 0 0 -14 11 0 0 14Z")+shape("M0 -10 7 0 0 10 -5 0Z","D")+
    shape("M-4 -3 0 -8 5 0 0 7 -4 2Z","A","L",1))

OUT = Path(__file__).resolve().parent.parent / 'assets' / 'enemies'
OUT.mkdir(parents=True, exist_ok=True)

def svg(palette, artwork):
    high, low, accent = palette
    light = '#f7e6db' if accent == '#ffe0f9' else accent
    color = dict(F='url(#armor)', A=accent, D=low, I='#111a2a', L=light)
    for key, value in color.items():
        artwork = artwork.replace(f'="{key}"', f'="{value}"')
    return f'''<svg xmlns="http://www.w3.org/2000/svg" width="72" height="72" viewBox="-32 -32 64 64">
    <defs><linearGradient id="armor" x1="0%" y1="0%" x2="88%" y2="100%">
      <stop offset="0" stop-color="{high}"/><stop offset="0.46" stop-color="{high}"/>
      <stop offset="1" stop-color="{low}"/>
    </linearGradient></defs>{artwork}</svg>
'''

if __name__ == "__main__":
    for name, (pal, limbs, body) in P.items():
        for layer, artwork in (("rig", limbs), ("core", body)):
            (OUT / f"{name}_{layer}.svg").write_text(svg(pal, artwork), encoding="utf-8")
