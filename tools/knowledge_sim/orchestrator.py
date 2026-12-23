#!/usr/bin/env python3
"""Parallel headless 6-DOF orchestrator for Lelievlet Zeilkennisbank.

Usage:
  python tools/knowledge_sim/orchestrator.py --suite overstag --workers 8 --mc 180 --outdir <dir>
  python tools/knowledge_sim/orchestrator.py --suite all --workers 8 --mc 180 --outdir <dir>
"""
import argparse
import concurrent.futures
import os
import subprocess
import sys
import time
from pathlib import Path

GODOT_EXE = r"C:\Users\caspe\Downloads\Godot_v4.8-stable_win64.exe\Godot_v4.8-stable_win64_console.exe"
REPO_DIR = Path(__file__).resolve().parents[2]

SUITES = {
    "overstag": "res://tools/knowledge_sim/run_overstag.gd",
    "gijp": "res://tools/knowledge_sim/run_gijp.gd",
    "hogerwal": "res://tools/knowledge_sim/run_hogerwal.gd",
    "lagerwal": "res://tools/knowledge_sim/run_lagerwal.gd",
    "mob": "res://tools/knowledge_sim/run_mob.gd",
    "basismodules": "res://tools/knowledge_sim/run_basismodules.gd",
}


def run_worker(suite: str, script: str, worker: int, total: int, mc: int, out_path: Path):
    cmd = [
        GODOT_EXE,
        "--headless",
        "--path",
        str(REPO_DIR),
        "--script",
        script,
        "--",
        "--worker",
        str(worker),
        "--total",
        str(total),
        "--mc",
        str(mc),
        "--out",
        str(out_path),
    ]
    t0 = time.time()
    proc = subprocess.run(cmd, capture_output=True, text=True, encoding="utf-8", errors="replace")
    dt = time.time() - t0
    if proc.returncode != 0:
        raise RuntimeError(
            f"[{suite} w={worker}] exit={proc.returncode} ({dt:.1f}s)\n"
            f"STDOUT:\n{proc.stdout[-1500:]}\nSTDERR:\n{proc.stderr[-1500:]}"
        )
    lines = 0
    if out_path.exists():
        with out_path.open("r", encoding="utf-8") as f:
            lines = sum(1 for _ in f)
    return worker, lines, dt


def run_suite(suite: str, workers: int, mc: int, outdir: Path) -> Path:
    script = SUITES[suite]
    outdir.mkdir(parents=True, exist_ok=True)
    part_paths = [outdir / f"{suite}_part_{w}.jsonl" for w in range(workers)]
    for p in part_paths:
        if p.exists():
            p.unlink()
    t0 = time.time()
    print(f"=== Running {suite} ({workers} workers, mc={mc}) ===", flush=True)
    total_rows = 0
    with concurrent.futures.ThreadPoolExecutor(max_workers=workers) as ex:
        futs = [
            ex.submit(run_worker, suite, script, w, workers, mc, part_paths[w])
            for w in range(workers)
        ]
        for f in concurrent.futures.as_completed(futs):
            w, n, dt = f.result()
            total_rows += n
            print(f"  [{suite}] worker {w}: {n} runs in {dt:.1f}s", flush=True)
    merged = outdir / f"{suite}.jsonl"
    with merged.open("w", encoding="utf-8") as out:
        for p in part_paths:
            if p.exists():
                out.write(p.read_text(encoding="utf-8"))
                p.unlink()
    print(f"=== Finished {suite}: {total_rows} runs in {time.time() - t0:.1f}s -> {merged} ===", flush=True)
    return merged


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--suite", default="all", choices=list(SUITES.keys()) + ["all"])
    ap.add_argument("--workers", type=int, default=8)
    ap.add_argument("--mc", type=int, default=180)
    ap.add_argument("--outdir", required=True)
    args = ap.parse_args()
    outdir = Path(args.outdir)
    to_run = list(SUITES.keys()) if args.suite == "all" else [args.suite]
    for s in to_run:
        run_suite(s, args.workers, args.mc, outdir)


if __name__ == "__main__":
    main()
