#!/usr/bin/env python3
"""Generate original, reproducible game SFX as 22.05 kHz mono PCM.

No samples, dependencies, or third-party assets. All values below shape a
stylized synthetic sound; short attacks and band-limited tails keep the
existing spoken/visual warning cues easy to distinguish in combat.
"""
from math import exp, pi, sin
from pathlib import Path
from random import Random
import argparse
import struct
import wave

RATE = 22050
TAU = 2.0 * pi
OUT = Path(__file__).resolve().parents[1] / "assets/audio/battle"

# (start, life, pitch start, pitch end, gain, harmonics, decay)
Tone = tuple[float, float, float, float, float, float, float]
# (start, life, gain, cutoff, noise transient decay, high pass mix)
Noise = tuple[float, float, float, float, float, float]
CLIPS: dict[str, tuple[list[Tone], list[Noise], float]] = {
    "shot_pistol": (
        [(0,.095,176,68,.72,.27,5.4),(.029,.028,960,450,.08,.30,3.8)],
        [(0,.052,.66,3300,5.2,.38),(.024,.058,.21,760,4.7,.08)], .63),
    "shot_piercer": (
        [(0,.114,600,136,.67,.55,4.8),(.008,.052,1120,402,.18,.33,4.8),(.045,.078,182,91,.19,.29,4.6)],
        [(0,.035,.36,4300,6.0,.45)], .58),
    "shot_shotgun": (
        [(0,.142,105,49,.88,.32,5.8),(.037,.075,142,76,.26,.22,3.9)],
        [(0,.110,.94,3100,5.9,.12),(.018,.103,.32,810,3.9,.07)], .69),
    "shot_arc": (
        [(0,.070,420,1380,.58,.53,3.0),(.020,.078,898,200,.27,.50,3.8),(.060,.070,470,145,.18,.27,4.4)],
        [(0,.070,.38,4050,4.0,.60),(.042,.045,.23,2400,4.2,.72)], .52),
    "shot_echo": (
        [(0,.117,118,78,.72,.32,3.6),(.067,.102,201,95,.28,.22,3.8),(.115,.101,322,169,.14,.16,3.9)],
        [(0,.063,.30,1100,5.0,.05)], .60),
    "shot_prism": (
        [(0,.152,1060,410,.60,.36,2.8),(.005,.133,1092,438,.44,.23,3.5),(.024,.123,374,247,.18,.21,3.3)],
        [(0,.045,.25,3100,6.3,.28)], .48),
    "shot_shock": (
        [(0,.143,156,53,.88,.73,3.8),(.038,.072,510,167,.22,.52,5.0)],
        [(0,.069,.43,1850,3.3,.47),(.064,.062,.12,4425,5.0,.42)], .64),
    "shot_frost": (
        [(0,.087,810,1250,.26,.07,3.2),(.065,.098,1526,602,.21,.10,3.6)],
        [(0,.148,.66,3500,3.6,.38),(.063,.080,.61,4420,3.3,.61)], .49),
    "shot_decoy": (
        [(0,.082,490,645,.63,.22,2.8),(.076,.084,730,939,.43,.15,2.8),(.160,.064,845,740,.19,.10,3.0)],
        [(0,.030,.12,2900,3.0,.60)], .48),
    "hit_normal": (
        [(0,.076,250,84,.58,.36,5.0)],
        [(0,.061,.55,2450,5.0,.32)], .57),
    "hit_resist": (
        [(0,.100,860,615,.50,.21,4.3),(.025,.068,1119,836,.21,.32,4.9)],
        [(0,.042,.40,4000,5.3,.72)], .48),
    "hit_weak": (
        [(0,.110,285,125,.42,.39,4.6),(.014,.123,610,970,.52,.21,3.5),(.077,.110,970,1130,.25,.14,3.0)],
        [(0,.039,.52,3200,5.7,.43)], .60),
    "kill": (
        [(0,.111,178,58,.72,.33,3.6),(.047,.125,333,269,.41,.24,3.0)],
        [(0,.085,.59,1620,4.8,.24),(.031,.075,.27,840,4.1,.07)], .60),
    "kill_heavy": (
        [(0,.150,145,55,.74,.42,4.4),(.076,.111,111,61,.62,.42,3.1),(.152,.126,261,151,.29,.23,3.3)],
        [(0,.102,.44,1380,4.2,.16),(.075,.095,.36,1600,4.9,.15)], .65),
    "kill_boss": (
        [(0,.180,150,54,.74,.41,3.8),(.094,.202,205,150,.41,.36,3.6),(.21,.252,293,293,.45,.25,3.1),(.272,.245,440,440,.39,.19,3.4),(.347,.227,587,565,.29,.12,3.1)],
        [(0,.169,.59,2600,4.3,.15),(.12,.181,.23,950,3.9,.06)], .69),
    "player_hurt": (
        [(0,.105,262,132,.56,.39,4.3),(.034,.116,117,69,.50,.28,3.1)],
        [(0,.070,.42,1300,3.8,.15)], .54),
}


def attack_tail(t: float, life: float, decay: float, ramp: float) -> float:
    return min(1.0, t / ramp) * min(1.0, (life - t) / .008) * exp(-decay * t / life)


def synth(name: str) -> bytes:
    tones, noises, peak = CLIPS[name]
    end = max(start + life for start, life, *_ in [*tones, *noises])
    pcm = [0.0] * (int(RATE * end) + 22)
    # Fixed seed from literal letters gives stable PCM across processes and
    # keeps every transient independent without storing sampled waveforms.
    rng = Random(sum((index + 11) * ord(char) for index, char in enumerate(name)))
    for start, life, hz0, hz1, gain, harmonics, decay in tones:
        base = int(RATE * start)
        for n in range(int(RATE * life)):
            t = n / RATE
            phase = TAU * (hz0*t + (hz1-hz0)*t*t / (2.0*life))
            voice = sin(phase) + .44*harmonics*sin(2.0*phase) + .28*harmonics*sin(3.0*phase)
            pcm[base+n] += gain * voice * attack_tail(t, life, decay, .0025)
    for start, life, gain, cutoff, decay, high_mix in noises:
        base = int(RATE * start)
        smooth = 0.0
        filt = 1.0 - exp(-TAU * cutoff / RATE)
        for n in range(int(RATE * life)):
            t = n / RATE
            raw = rng.uniform(-1.0, 1.0)
            smooth += (raw - smooth) * filt
            pcm[base+n] += gain * ((1.0-high_mix)*smooth + high_mix*(raw-smooth)) * attack_tail(t, life, decay, .002)
    # Normalize after mixing; values leave headroom when different voices overlap.
    scale = int(32767 * peak) / max(abs(fr) for fr in pcm)
    return b"".join(struct.pack("<h", round(v * scale)) for v in pcm)


def main() -> None:
    cli = argparse.ArgumentParser(description=__doc__)
    cli.add_argument("--output", type=Path, default=OUT)
    dest = cli.parse_args().output
    dest.mkdir(parents=True, exist_ok=True)
    for name in CLIPS:
        with wave.open(str(dest / f"{name}.wav"), "wb") as file:
            file.setparams((1, 2, RATE, 0, "NONE", "not compressed"))
            file.writeframes(synth(name))
    print(f"{len(CLIPS)} original short PCM effects into {dest}")


if __name__ == "__main__":
    main()
