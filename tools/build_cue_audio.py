"""Build the original short game cues (mono PCM, 22.05 kHz, no dependencies)."""
from pathlib import Path
from math import sin, pi
import struct
import wave

ROOT = Path(__file__).resolve().parents[1] / "assets/audio"
ROOT.mkdir(parents=True, exist_ok=True)
RATE = 22050
# Name: (start time, duration, start Hz, end Hz, relative level).
PHRASES = {
    "warning": [(0.0,.115,282,320,.76),(.16,.15,355,528,1.0)],
    "counter": [(0.0,.12,438,480,.66),(.088,.22,613,636,.77)],
    "crew_down": [(0.0,.18,510,338,.79),(.20,.15,284,213,1.0)],
    "objective": [(0.0,.12,391,392,.62),(.09,.13,493,495,.64),(.18,.20,587,593,.72)],
    "preview": [(0.0,.15,520,534,.65),(.12,.17,654,659,.65)],
}
for name, notes in PHRASES.items():
    data = [0.0] * int(RATE * (max(s+d for s,d,*_ in notes)+.045))
    for start, duration, f1, f2, volume in notes:
        for i in range(int(RATE*duration)):
            t = i / RATE
            gain = min(t/.018, 1.0) * max(0.0, 1-t/duration)**1.25
            a = 2*pi*(f1*t + (f2-f1)*t*t/(2*duration))
            wavelet = sin(a) + .25*sin(2*a) + .085*sin(3*a)
            data[int(start*RATE)+i] += volume*gain*wavelet
    scale = 17000 / max(map(abs,data))
    with wave.open(str(ROOT / (name + ".wav")), "wb") as out:
        out.setparams((1,2,RATE,0,"NONE","not compressed"))
        out.writeframes(b"".join(struct.pack("<h", round(x*scale)) for x in data))
