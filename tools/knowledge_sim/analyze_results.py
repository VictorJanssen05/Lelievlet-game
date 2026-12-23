#!/usr/bin/env python3
"""Deep statistical analysis of 6-DOF sailing simulation JSONL outputs.
Computes controlled hypothesis tables, wind-strength breakdowns, gust-handling comparisons,
and Monte Carlo correlations / top-vs-bottom quartile profiles for all 6 suites.
"""
import argparse
import json
import math
from collections import defaultdict
from pathlib import Path
from statistics import mean, median


def load_jsonl(path: Path):
    rows = []
    if not path.exists():
        return rows
    with path.open("r", encoding="utf-8") as f:
        for line in f:
            line = line.strip()
            if line:
                rows.append(json.loads(line))
    return rows


def pearson(xs, ys):
    n = len(xs)
    if n < 3:
        return 0.0
    mx, my = mean(xs), mean(ys)
    num = sum((x - mx) * (y - my) for x, y in zip(xs, ys))
    dx = math.sqrt(sum((x - mx) ** 2 for x in xs))
    dy = math.sqrt(sum((y - my) ** 2 for y in ys))
    return num / (dx * dy) if dx > 1e-9 and dy > 1e-9 else 0.0


def fmt_table(headers, rows):
    widths = [max(len(str(h)), max((len(str(r[i])) for r in rows), default=0)) for i, h in enumerate(headers)]
    out = [" | ".join(str(h).ljust(widths[i]) for i, h in enumerate(headers))]
    out.append("-+-".join("-" * w for w in widths))
    for r in rows:
        out.append(" | ".join(str(r[i]).ljust(widths[i]) for i in range(len(headers))))
    return "\n".join(out)


def analyze_overstag(rows):
    print("\n================ OVERSTAG ================")
    print(f"Total runs: {len(rows)}, NaN: {sum(1 for r in rows if r.get('nan_hit'))}, OK: {sum(1 for r in rows if r.get('tack_ok'))}")
    by_group = defaultdict(list)
    for r in rows:
        by_group[r["group"]].append(r)

    for grp in ["hyp_hike", "hyp_trim", "hyp_rudder", "hyp_rudder_exit", "hyp_main_bak", "hyp_main_luff", "hyp_bak_angle", "hyp_aanspring", "hyp_board", "hyp_gust"]:
        grows = by_group.get(grp, [])
        if not grows:
            continue
        print(f"\n--- {grp} ---")
        trows = []
        for r in sorted(grows, key=lambda x: (x["ws"], x["tag"])):
            trows.append([
                f"{r['ws']:.1f}", r["tag"], "OK" if r["tack_ok"] else "NO",
                f"{r['upwind_gain_m']:+.2f}", f"{r['upw_post8_m']:+.2f}",
                f"{r['min_u']:.2f}", f"{r['u_exit8']:.2f}",
                f"{r['avg_lee_deg']:.1f}", f"{r['lat_drift_8m']:.2f}",
                f"{r['heel_p0_deg']:.1f}/{r['heel_p2_deg']:.1f}",
                f"{r['max_cb_sep']:.2f}", f"{r['max_rud_sep']:.2f}",
            ])
        print(fmt_table(
            ["ws", "tag", "ok", "upw", "upw8", "minU", "u8", "lee°", "lat8m", "heel0/2", "cbSep", "rudSep"],
            trows
        ))

    mc = [r for r in by_group.get("monte_carlo", []) if r["tack_ok"]]
    if mc:
        print(f"\n--- Monte Carlo Overstag (n={len(mc)} OK / {len(by_group['monte_carlo'])}) ---")
        # Composite score: upwind_gain + 3*min_u + 2*u_exit8 - 0.35*avg_lee - 2*lat_drift
        for r in mc:
            r["_score"] = r["upwind_gain_m"] + 3.0 * r["min_u"] + 2.0 * r["u_exit8"] - 0.35 * r["avg_lee_deg"] - 2.0 * r["lat_drift_8m"]
        feats = ["start_u", "start_twa", "hike_p0", "hike_p1", "hike_p2", "trim_p0", "trim_p2", "rud_p0", "rud_p1", "main_bak", "main_p0_end", "bak_until", "main_dur", "jib_delay", "exit_rud_bias"]
        crows = []
        for f in feats:
            xs = [float(r[f]) for r in mc]
            crows.append([
                f,
                f"{pearson(xs, [r['upwind_gain_m'] for r in mc]):+.3f}",
                f"{pearson(xs, [r['min_u'] for r in mc]):+.3f}",
                f"{pearson(xs, [r['avg_lee_deg'] for r in mc]):+.3f}",
                f"{pearson(xs, [r['lat_drift_8m'] for r in mc]):+.3f}",
                f"{pearson(xs, [r['_score'] for r in mc]):+.3f}",
            ])
        print(fmt_table(["feature", "r(upw)", "r(minU)", "r(lee°)", "r(lat8)", "r(score)"], crows))
        mc_s = sorted(mc, key=lambda r: r["_score"])
        k = max(1, len(mc_s) // 6)
        bot, top = mc_s[:k], mc_s[-k:]
        print(f"Top {k} vs Bottom {k} averages:")
        for f in ["upwind_gain_m", "min_u", "u_exit8", "avg_lee_deg", "lat_drift_8m", "hike_p0", "hike_p2", "trim_p0", "trim_p2", "rud_p0", "rud_p1", "main_bak", "bak_until", "main_dur", "exit_rud_bias"]:
            print(f"  {f:15s}: TOP={mean(r[f] for r in top):+6.2f}  BOT={mean(r[f] for r in bot):+6.2f}")


def analyze_gijp(rows):
    print("\n================ GIJP ================")
    print(f"Total runs: {len(rows)}, NaN: {sum(1 for r in rows if r.get('nan_hit'))}, OK: {sum(1 for r in rows if r.get('gybe_ok'))}, Klap: {sum(1 for r in rows if r.get('klapgijp'))}")
    by_group = defaultdict(list)
    for r in rows:
        by_group[r["group"]].append(r)

    for grp in ["hyp_sheet_in", "hyp_ease_delay", "hyp_sheet_out", "hyp_rudder", "hyp_hike", "hyp_trim", "hyp_board", "hyp_gust"]:
        grows = by_group.get(grp, [])
        if not grows:
            continue
        print(f"\n--- {grp} ---")
        trows = []
        for r in sorted(grows, key=lambda x: (x["ws"], x["tag"])):
            trows.append([
                f"{r['ws']:.1f}", r["tag"], "KLAP" if r["klapgijp"] else "ok",
                f"{r['peak_gybe_roll_Nm']:.0f}", f"{r['max_heel_deg']:.1f}", f"{r['max_p_roll_dps']:.0f}",
                f"{r['broach_overshoot_deg']:.1f}", f"{r['min_u']:.2f}", f"{r['u_after6']:.2f}", f"{r['boom_in_water_s']:.2f}"
            ])
        print(fmt_table(["ws", "tag", "klap", "rollNm", "heel°", "pRoll°/s", "broach°", "minU", "u6", "wetS"], trows))

    mc = [r for r in by_group.get("monte_carlo", []) if r["gybe_ok"]]
    if mc:
        print(f"\n--- Monte Carlo Gijp (n={len(mc)} OK / {len(by_group['monte_carlo'])}) ---")
        feats = ["start_twa", "start_u", "sheet_in", "sheet_out", "ease_delay_s", "rudder", "hike_before", "hike_after", "trim_x", "board"]
        crows = []
        for f in feats:
            xs = [float(r[f]) for r in mc]
            crows.append([
                f,
                f"{pearson(xs, [r['peak_gybe_roll_Nm'] for r in mc]):+.3f}",
                f"{pearson(xs, [r['max_heel_deg'] for r in mc]):+.3f}",
                f"{pearson(xs, [r['broach_overshoot_deg'] for r in mc]):+.3f}",
                f"{pearson(xs, [r['u_after6'] for r in mc]):+.3f}",
            ])
        print(fmt_table(["feature", "r(klapNm)", "r(heel°)", "r(broach°)", "r(u6)"], crows))


def analyze_hogerwal(rows):
    print("\n================ HOGERWAL ================")
    print(f"Total runs: {len(rows)}, NaN: {sum(1 for r in rows if r.get('nan_hit'))}, 0-impact: {sum(1 for r in rows if r['impacts'] == 0)}")
    by_group = defaultdict(list)
    for r in rows:
        by_group[r["group"]].append(r)

    for grp in ["hyp_curve", "hyp_sheet", "hyp_hike", "hyp_trim", "hyp_tack_quality", "hyp_board", "hyp_gust"]:
        grows = by_group.get(grp, [])
        if not grows:
            continue
        print(f"\n--- {grp} ---")
        trows = []
        for r in sorted(grows, key=lambda x: (x["ws"], x["tag"])):
            trows.append([
                f"{r['ws']:.1f}", r["tag"], str(r["impacts"]),
                f"{r['min_clearance_m']:.2f}", f"{r['end_clearance_m']:.2f}",
                f"{r['lateral_err_m']:.2f}", f"{r['end_speed_ms']:.2f}", f"{r['end_normal_speed_ms']:.2f}",
                f"{r['end_twa_deg']:.1f}", f"{r['avg_lee_approach_deg']:.1f}"
            ])
        print(fmt_table(["ws", "tag", "imp", "minC", "endC", "latErr", "vEnd", "vnEnd", "endTWA", "lee°"], trows))

    mc = [r for r in by_group.get("monte_carlo", []) if not r["nan_hit"]]
    if mc:
        print(f"\n--- Monte Carlo Hogerwal (n={len(mc)}) ---")
        feats = [f for f in ["start_twa", "start_u", "pos_x", "pos_z", "t_tack", "main_bak", "bak_until", "end_twa_cmd", "brake_mid_sheet", "hike_approach", "trim_approach"] if f in mc[0]]
        crows = []
        for f in feats:
            xs = [float(r[f]) for r in mc]
            crows.append([
                f,
                f"{pearson(xs, [r['lateral_err_m'] for r in mc]):+.3f}",
                f"{pearson(xs, [r['err_from_5cm_m'] for r in mc]):+.3f}",
                f"{pearson(xs, [r['end_speed_ms'] for r in mc]):+.3f}",
                f"{pearson(xs, [float(r['impacts'] > 0) for r in mc]):+.3f}",
            ])
        print(fmt_table(["feature", "r(latErr)", "r(err5cm)", "r(vEnd)", "r(impact)"], crows))


def analyze_lagerwal(rows):
    print("\n================ LAGERWAL ================")
    print(f"Total runs: {len(rows)}, NaN: {sum(1 for r in rows if r.get('nan_hit'))}, EarlyImp: {sum(1 for r in rows if r['early_impacts'] > 0)}")
    by_group = defaultdict(list)
    for r in rows:
        by_group[r["group"]].append(r)

    for grp in ["hyp_compactness", "hyp_luff_sheet", "hyp_bak_release", "hyp_jib_drop", "hyp_turn_up", "hyp_turn_rudder", "hyp_trim", "hyp_hike", "hyp_gust"]:
        grows = by_group.get(grp, [])
        if not grows:
            continue
        print(f"\n--- {grp} ---")
        trows = []
        for r in sorted(grows, key=lambda x: (x["ws"], x["tag"])):
            trows.append([
                f"{r['ws']:.1f}", r["tag"], f"{r['impacts']}/{r['early_impacts']}",
                f"{r['arrival_speed_ms']:.2f}", f"{r['arrival_normal_ms']:.2f}",
                f"{r['parallel_err_deg']:.1f}", f"{r['max_dist_from_dock_m']:.1f}",
                f"{r['along_span_m']:.1f}", f"{r['footprint_area_m2']:.0f}", f"{r['dur_s']:.1f}"
            ])
        print(fmt_table(["ws", "tag", "imp/e", "vArr", "vnArr", "parErr°", "maxD", "span", "area", "dur"], trows))

    mc = [r for r in by_group.get("monte_carlo", []) if not r["nan_hit"]]
    if mc:
        print(f"\n--- Monte Carlo Lagerwal (n={len(mc)}) ---")
        feats = ["start_dist_m", "start_u", "luff_sheet", "bak_release_twa", "jib_drop_dist_m", "turn_up_dist_m", "turn_rudder", "turn_trim_x", "turn_hike_z"]
        crows = []
        for f in feats:
            xs = [float(r[f]) for r in mc]
            crows.append([
                f,
                f"{pearson(xs, [r['arrival_speed_ms'] for r in mc]):+.3f}",
                f"{pearson(xs, [r['parallel_err_deg'] for r in mc]):+.3f}",
                f"{pearson(xs, [r['footprint_area_m2'] for r in mc]):+.3f}",
                f"{pearson(xs, [float(r['early_impacts'] > 0) for r in mc]):+.3f}",
            ])
        print(fmt_table(["feature", "r(vArr)", "r(parErr)", "r(area)", "r(earlyImp)"], crows))


def analyze_mob(rows):
    print("\n================ MOB ================")
    print(f"Total runs: {len(rows)}, PickedUp: {sum(1 for r in rows if r['picked_up'])}, Windward: {sum(1 for r in rows if r['windward_ok'])}")
    by_group = defaultdict(list)
    for r in rows:
        by_group[r["group"]].append(r)

    for grp in ["hyp_course_compact", "hyp_p1_hike", "hyp_dwarspeiling", "hyp_slip_hike", "hyp_slip_trim", "hyp_brake_dist", "hyp_gust"]:
        grows = by_group.get(grp, [])
        if not grows:
            continue
        print(f"\n--- {grp} ---")
        trows = []
        for r in sorted(grows, key=lambda x: (x["ws"], x["tag"])):
            trows.append([
                f"{r['ws']:.1f}", r["tag"], "OK" if r["picked_up"] else "NO",
                "LOEF" if r["windward_ok"] else "lij",
                f"{r['best_dist_m']:.2f}", f"{r['pickup_speed_ms']:.2f}",
                f"{r['max_dist_mob_m']:.1f}", f"{r['footprint_area_m2']:.0f}", f"{r['t_pickup_s']:.1f}",
                f"{r['p1_bear_s']:.1f}"
            ])
        print(fmt_table(["ws", "tag", "ok", "side", "bestD", "vPick", "maxD", "area", "tPick", "bearS"], trows))

    mc = [r for r in by_group.get("monte_carlo", []) if not r["nan_hit"]]
    if mc:
        print(f"\n--- Monte Carlo MOB (n={len(mc)}) ---")
        feats = ["start_twa", "start_u", "p1_hike", "p1_trim", "p1_run_lengths", "dwars_deg", "slip_hike", "slip_trim", "brake_start_m"]
        crows = []
        for f in feats:
            xs = [float(r[f]) for r in mc]
            crows.append([
                f,
                f"{pearson(xs, [r['best_dist_m'] for r in mc]):+.3f}",
                f"{pearson(xs, [r['pickup_speed_ms'] for r in mc]):+.3f}",
                f"{pearson(xs, [r['max_dist_mob_m'] for r in mc]):+.3f}",
                f"{pearson(xs, [float(r['picked_up']) for r in mc]):+.3f}",
            ])
        print(fmt_table(["feature", "r(bestD)", "r(vPick)", "r(maxD)", "r(ok)"], crows))


def analyze_basis(rows):
    print("\n================ BASISMODULES ================")
    print(f"Total runs: {len(rows)}, Completed: {sum(1 for r in rows if r['completed'])}, NaN: {sum(1 for r in rows if r.get('nan_hit'))}")
    by_ex_grp = defaultdict(list)
    for r in rows:
        by_ex_grp[(r["exercise"], r["group"])].append(r)

    for ex in ["boei_rondje", "driehoek", "achtje"]:
        print(f"\n*** BASISMODULE: {ex.upper()} ***")
        for grp in ["hyp_base", "hyp_rudder", "hyp_trim_sail", "hyp_hike", "hyp_trim_x", "hyp_margin", "hyp_board_downwind", "hyp_gusts"]:
            grows = by_ex_grp.get((ex, grp), [])
            if not grows:
                continue
            print(f"\n--- {ex} / {grp} ---")
            trows = []
            for r in sorted(grows, key=lambda x: (x["ws"], x["tag"])):
                trows.append([
                    f"{r['ws']:.1f}", r["tag"], "OK" if r["completed"] else f"{r['wps_reached']}/{r['wps_total']}",
                    f"{r['time_s']:.1f}", f"{r['dist_sailed_m']:.0f}",
                    f"{r['avg_speed_ms']:.2f}", f"{r['min_u']:.2f}", f"{r['avg_lee_deg']:.1f}",
                    f"{r['max_heel_deg']:.1f}", f"{r['klapgijpen']}"
                ])
            print(fmt_table(["ws", "tag", "done", "time", "dist", "avgV", "minU", "lee°", "heel°", "klap"], trows))


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--indir", required=True)
    ap.add_argument("--suite", default="all")
    args = ap.parse_args()
    d = Path(args.indir)
    fns = {
        "overstag": analyze_overstag,
        "gijp": analyze_gijp,
        "hogerwal": analyze_hogerwal,
        "lagerwal": analyze_lagerwal,
        "mob": analyze_mob,
        "basismodules": analyze_basis,
    }
    targets = list(fns.keys()) if args.suite == "all" else [args.suite]
    for s in targets:
        p = d / f"{s}.jsonl"
        if p.exists():
            fns[s](load_jsonl(p))


if __name__ == "__main__":
    main()
