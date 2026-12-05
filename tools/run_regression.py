"""Run all local Godot suites without writing to a normal Linux user save."""
import argparse
from concurrent.futures import ThreadPoolExecutor
import os
from pathlib import Path
import subprocess
from tempfile import TemporaryDirectory

ROOT = Path(__file__).resolve().parents[1]

def main():
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("--godot", default="godot")
    p.add_argument("--logs", type=Path, default=Path("qa-results"))
    p.add_argument("--jobs", type=int, default=4)
    p.add_argument("--seed", type=int, default=60201)
    p.add_argument("--timeout", type=int, default=240, help="maximum seconds per scene (F13 geometry can take several minutes)")
    args = p.parse_args()
    args.logs.mkdir(parents=True, exist_ok=True)
    args.logs = args.logs.resolve()
    if not 1 <= args.jobs <= 8:
        p.error("--jobs must be 1 through 8")
    if args.timeout < 30:
        p.error("--timeout must be at least 30 seconds")
    import_env = dict(os.environ, GODOT_SILENCE_ROOT_WARNING="1")
    with TemporaryDirectory(prefix="abyss-import-") as isolated:
        import_env.update(XDG_DATA_HOME=isolated, XDG_CACHE_HOME=isolated, XDG_CONFIG_HOME=isolated)
        imp = subprocess.run(
            [args.godot, "--headless", "--path", str(ROOT), "--editor", "--import", "--quit"],
            env=import_env, capture_output=True, text=True, timeout=150, check=False,
        )
    import_log = imp.stdout + imp.stderr
    (args.logs / "import.log").write_text(import_log, encoding="utf-8")
    if imp.returncode or "SCRIPT ERROR" in import_log:
        print("FAIL import")
        return 1
    suites = [(item.stem, ["res://tests/" + item.name]) for item in sorted((ROOT / "tests").glob("*_test.tscn"))]
    suites += [(name, ["--script", "res://tests/" + name + ".gd"]) for name in ("layer_mission_test", "risk_rooms_test", "risk_deep_test", "f05_shunt_test", "lower_exploration_test", "endless_mission_test", "endless_districts_test", "expedition_routes_test", "expedition_escort_probe", "fusion_ring_probe", "facility_art_test", "risk_wager_test", "risk_wager_diversity_test")]

    def verify(case):
        name, entry = case
        suffix = ["--skip-preview"] if name == "boss_practice_health_test" else ["--skip-preview", f"--seed={args.seed}"]
        with TemporaryDirectory(prefix=f"abyss-{name}-") as isolate:
            env = dict(import_env, XDG_DATA_HOME=isolate, XDG_CACHE_HOME=isolate, XDG_CONFIG_HOME=isolate)
            try:
                r = subprocess.run(
                    [args.godot, "--headless", "--path", str(ROOT), *entry, "--fixed-fps", "60", "--", *suffix],
                    text=True, capture_output=True, timeout=args.timeout, check=False, env=env,
                )
                output = r.stdout + r.stderr
                passed = r.returncode == 0 and "SCRIPT ERROR" not in output
            except subprocess.TimeoutExpired as e:
                output = (e.stdout or b"").decode(errors="replace") + "\nTIMEOUT\n"
                passed = False
        (args.logs / (name + ".log")).write_text(output, encoding="utf-8")
        outcome = next((line.strip() for line in reversed(output.splitlines()) if line.strip()), "")
        return name, passed, outcome

    with ThreadPoolExecutor(args.jobs) as pool:
        results = list(pool.map(verify, suites))
    for name, passed, outcome in results:
        print(f"{'PASS' if passed else 'FAIL'} {name}: {outcome}")
    print(f"{sum(passed for _, passed, _ in results)}/{len(results)} suites passed")
    return 0 if all(passed for _, passed, _ in results) else 1

if __name__ == "__main__":
    raise SystemExit(main())
