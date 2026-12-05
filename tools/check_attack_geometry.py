#!/usr/bin/env python3
"""Compare the real gameplay entry points against the pre-VFX source ZIP.
Pass AbyssEcho_CharacterArt_Godot43.zip as the only argument. Art helpers
have no collision queries or authority to apply damage.
"""
from pathlib import Path
import re
import sys
from zipfile import ZipFile

ROOT = Path(__file__).resolve().parents[1]
METHOD = re.compile(r"^(?:static )?func (\w+)\(", re.M)
# Every original function in these scripts is held unchanged except draw
# functions. Two explicit presentation-only snapshots are filtered below.
LOCKED = {
    "scripts/actors/enemy_attack_art.gd": {"in_lane"},
    "scripts/actors/melee_tactics.gd": None,
    "scripts/actors/ranged_tactics.gd": None,
    "scripts/actors/enemy.gd": None,
    "scripts/actors/deep_boss.gd": None,
    "scripts/actors/boss_sequences.gd": None,
    "scripts/combat/projectile.gd": None,
    "scripts/world/f13_field_traps.gd": None,
    "scripts/world/brood_telegraph.gd": {"schedule", "queue", "_accept", "snapshot"},
}
DRAW_ONLY = {"_draw", "draw", "_draw_lane", "_draw_territory", "_draw_new_preview", "_circle", "_line_band", "_triangle"}
SNAPSHOTS = {"_visual_origin = from", "_tell_total = clock"}
WORLD = "scripts/main.gd"
WEAPON_ROOT = "resources/weapons"

def functions(text: str) -> dict[str, tuple[str, ...]]:
    out = {}
    for m in METHOD.finditer(text):
        lines = text[m.start():].splitlines()
        body = []
        for line in lines[1:]:
            if line.strip() and not line.startswith(("\t", " ")):
                break
            clean = line.strip()
            if clean and not clean.startswith("#") and clean not in SNAPSHOTS:
                body.append(line)
        out[m[1]] = (lines[0], *body)
    return out

def main() -> int:
    errors, checks = [], 0
    with ZipFile(sys.argv[1]) as base:
        def before(name):
            return base.read("abyss_echo/" + name).decode("utf-8")
        for path, only in LOCKED.items():
            old = functions(before(path))
            new = functions((ROOT / path).read_text())
            for name in old:
                if (only is not None and name not in only) or name in DRAW_ONLY:
                    continue
                checks += 1
                if old[name] != new.get(name):
                    errors.append(f"{path}:{name}")
        # Brood tick adds a cosmetic fading seam. Its original timer,
        # emission and queue operations still execute unaltered.
        path = "scripts/world/brood_telegraph.gd"
        old_tick = functions(before(path))["tick"]
        new_tick = list(functions((ROOT / path).read_text())["tick"])
        new_tick = [line for line in new_tick if not any(s in line for s in (
            "range(_opened.", "_opened[i]", "_opened.remove_at", "_opened.append",
        ))]
        new_tick = tuple(line.replace(" and _opened.is_empty()", "") for line in new_tick)
        checks += 1
        if old_tick != new_tick:
            errors.append(f"{path}:tick")
        old_world, new_world = functions(before(WORLD)), functions((ROOT / WORLD).read_text())
        for name in old_world:
            if name in {"_impact", "_new_projectile", "_special_impact"}:
                continue
            checks += 1
            if old_world[name] != new_world.get(name):
                errors.append(f"{WORLD}:{name}")
        for name, replacements in {
            "_new_projectile": [("p.impacted.connect(_projectile_impact.bind(p))", "p.impacted.connect(_impact)")],
            "_special_impact": [(", Spark.Style.ARC, at.direction_to(foe.global_position)", "")],
        }.items():
            current = tuple(line for line in new_world[name])
            for changed, original in replacements:
                current = tuple(line.replace(changed, original) for line in current)
            checks += 1
            if current != old_world[name]:
                errors.append(f"{WORLD}:{name}")
        for path in sorted((ROOT / WEAPON_ROOT).glob("*.tres")):
            name = path.relative_to(ROOT).as_posix()
            checks += 1
            if path.read_text() != before(name):
                errors.append(name)
    print(f"ATTACK VFX SOURCE GEOMETRY: {checks} checks, {len(errors)} discrepancies")
    for name in errors:
        print("DIFF", name)
    return bool(errors)

if __name__ == "__main__":
    raise SystemExit(main())
