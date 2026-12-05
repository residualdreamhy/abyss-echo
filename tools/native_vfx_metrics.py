#!/usr/bin/env python3
"""Label and compare renderer PNGs from native_vfx_audit.tscn (Pillow only)."""
import argparse
from itertools import combinations
import json
from pathlib import Path

from PIL import Image, ImageChops, ImageDraw, ImageFont


def load(root, panel, row):
    return Image.open(root / f"{panel}-{row:02}.png").convert("RGBA")


def cells(sheet, meta):
    width, height = meta["size"]
    return [sheet.crop((col * width, 0, (col + 1) * width, height))
            for col in range(len(meta["columns"]))]


def silhouette(image):
    """Ignore hue and uniform alpha change; threshold against each frame peak."""
    alpha = image.getchannel("A")
    level = max(12, round(alpha.getextrema()[1] * 0.39))
    return alpha.point([0 if value < level else 255 for value in range(256)])


def difference(a, b):
    union = ImageChops.lighter(a, b).histogram()[255]
    diff = ImageChops.difference(a, b).histogram()[255]
    return {"changed": diff, "union": union, "distance": round(diff / union, 5) if union else 0.0}


def montage(before, after, panel, meta, dest):
    width, height = meta["size"]
    columns = meta["columns"]
    rows = meta["rows"]
    font = ImageFont.truetype("DejaVuSans.ttf", 15)
    small = ImageFont.truetype("DejaVuSans.ttf", 13)
    gutter, titles = 150, 54
    chunk = 3 if panel == "deep" else len(rows)
    for first in range(0, len(rows), chunk):
        rows_here = min(chunk, len(rows) - first)
        # Main panels have true 1x samples. Wider boss pairs are separate
        # assets, so no ~7000-pixel-wide comparison or resampling is needed.
        both = panel != "deep"
        versions = [("BEFORE", before), ("AFTER", after)] if both else [("AFTER", after), ("BEFORE", before)]
        version_groups = [versions] if both else [[version] for version in versions]
        for group in version_groups:
            stride = width * len(columns) + 10
            sheet = Image.new("RGBA", (gutter + stride * len(group), titles + rows_here * height), "#101825")
            pen = ImageDraw.Draw(sheet)
            for side, (label, source) in enumerate(group):
                x = gutter + side * stride
                pen.text((x + 10, 4), f"{label} / {panel.upper()} / Godot 4.3 native pixels", fill="#f0f6fe", font=font)
                for col, stage in enumerate(columns):
                    pen.text((x + col * width + 9, 29), stage, fill="#b4d4ed", font=small)
                for i in range(rows_here):
                    y = titles + i * height
                    pen.rectangle((x, y, x + stride - 12, y + height - 1), fill="#182233")
                    sheet.alpha_composite(load(source, panel, first + i), (x, y))
                    for col in range(len(columns)):
                        xx = x + col * width
                        pen.line((xx, y, xx, y + height - 1), fill="#304159")
                    pen.line((x, y, x + stride - 12, y), fill="#304159")
                    if side == 0:
                        pen.text((9, y + 12), rows[first + i], fill="#dce8f3", font=small)
            extra = "" if both else f"-{group[0][0].lower()}-{first + 1:02}"
            sheet.convert("RGB").save(dest / f"{panel}{extra}-1x.png", optimize=True)


def main():
    cli = argparse.ArgumentParser(description=__doc__)
    cli.add_argument("before", type=Path)
    cli.add_argument("after", type=Path)
    cli.add_argument("output", type=Path)
    args = cli.parse_args()
    args.output.mkdir(parents=True, exist_ok=True)
    manifest = json.loads((args.after / "manifest.json").read_text())
    assert manifest == json.loads((args.before / "manifest.json").read_text())
    report = {"method":"1x RGBA read-back; per-cell alpha ≥ max(12,39% peak); symmetric pixel difference / union; hue and uniform fade intentionally ignored."}
    failures = []
    for revision in ("before", "after"):
        root = getattr(args,revision)
        masks = {
            panel: [[silhouette(frame) for frame in cells(load(root, panel, row), meta)]
                    for row in range(len(meta["rows"]))]
            for panel, meta in manifest.items()
        }
        hit_pairs = {}
        for a,b in combinations(range(9),2):
            sample_a, sample_b = masks["impacts"][a][0], masks["impacts"][b][0]
            name = f"{manifest['impacts']['rows'][a]} / {manifest['impacts']['rows'][b]}"
            hit_pairs[name] = difference(sample_a,sample_b)
        phase_pairs = {}
        for panel in ("ordinary","front","traps","deep"):
            for row, name in enumerate(manifest[panel]["rows"]):
                phase_pairs[name] = {}
                for a,b in combinations(range(3),2):
                    phase = f"{manifest[panel]['columns'][a]} / {manifest[panel]['columns'][b]}"
                    phase_pairs[name][phase] = difference(masks[panel][row][a],masks[panel][row][b])
        f06 = cells(load(root,"deep",2),manifest["deep"])[0].getchannel("A")
        w,h = f06.size
        def interior(x,y):
            # Centres match stage fixture injection exactly. 24 px interior
            # avoids sampling the shared 48 px warning border.
            return sum(v >= 28 for v in f06.crop((w//2+x-12,h//2+y-12,w//2+x+12,h//2+y+12)).tobytes())
        report[revision] = {
            "weapon_impact_pairs": hit_pairs,
            "phase_pairs": phase_pairs,
            "f06_interior_pixels_ge_alpha_28": {
                "left_fake":interior(-145,-80),
                "middle_real":interior(0,58),
                "right_fake":interior(145,-80),
                "sample_area":576,
            }
        }
        if revision == "after":
            failures += [key for key,value in hit_pairs.items() if value["changed"] < 9 or value["distance"] < 0.04]
            failures += [name + " (" + key + ")" for name, phases in phase_pairs.items() for key,value in phases.items()
                         if value["changed"] < 9 or value["distance"] < 0.015]
            f06_test = report[revision]["f06_interior_pixels_ge_alpha_28"]
            if f06_test["middle_real"] <= 2.5 * max(1,f06_test["left_fake"],f06_test["right_fake"]):
                failures.append("F06 real interior requires ≥2.5x fake interior")
    for panel, meta in manifest.items():
        montage(args.before,args.after,panel,meta,args.output)
    report["failures"] = failures
    (args.output / "pixel-metrics.json").write_text(json.dumps(report,indent=2))
    hit = report["after"]["weapon_impact_pairs"]
    phase = report["after"]["phase_pairs"]
    distinct = sum(metric["distance"] > 0 for metric in report["before"]["weapon_impact_pairs"].values())
    print(f"Before: {distinct}/36 impact-pair silhouettes differ.")
    print(f"After: {len(hit)}/36 impact pairs measured; min distance {min(v['distance'] for v in hit.values()):.3f}.")
    print(f"After: {sum(map(len,phase.values()))} phase pairs measured; {len(failures)} below thresholds.")
    if failures:
        print("FAIL:", ", ".join(failures))
        raise SystemExit(1)


if __name__ == "__main__":
    main()
