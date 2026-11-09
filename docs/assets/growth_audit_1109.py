"""逐段复核 balance_run JSON。例：python analyze.py m0.json m18.json"""
import argparse
import json
from collections import Counter
from pathlib import Path
from statistics import median


def describe(values):
    return round(median(values), 2) if values else None


def pair_key(record):
    return (tuple(record["squad"]), record["seed"], record["placebo"],
            record["tier"], record["diff"], record["bot"], record["data"]["meta"])


def read_runs(path):
    records = json.loads(path.read_text(encoding="utf-8-sig"))["records"]
    runs = {pair_key(record): record["data"] for record in records}
    if len(runs) != len(records):
        raise ValueError(f"{path}: duplicate pairing keys")
    return runs


def risk(deaths, n):
    """Wilson 95% interval per run, descriptive for the fixed starts/seed panel."""
    if not n:
        return {"n": 0, "deaths": 0, "pct": None, "wilson95": None}
    p = deaths / n
    z = 1.959963984540054
    denom = 1 + z * z / n
    center = (p + z * z / (2 * n)) / denom
    radius = z * ((p * (1 - p) / n + z * z / (4 * n * n)) ** 0.5) / denom
    return {"n": n, "deaths": deaths, "pct": round(100 * p, 1),
            "wilson95": [round(100 * max(0, center - radius), 1),
                         round(100 * min(1, center + radius), 1)]}


def wave_windows(data):
    """Integer log seconds. Use [start,end) throughout, including same-second death."""
    def window(group, start):
        at_risk = [d for d in group if d["t"] >= start]
        deaths = sum(not d["win"] and d["t"] < start + 15 for d in at_risk)
        return risk(deaths, len(at_risk))

    by_time = {}
    for d in data:
        # hl.hp counts nonzero spawned enemy HP; h.n alone is the planned size.
        for t in {h["t"] for h in d["hordes"] if h["hp"] > 0 and 210 <= h["t"] < 450}:
            by_time.setdefault(t, []).append(d)
    events = {}
    for t, exposed in sorted(by_time.items()):
        next_window = window(exposed, t + 15)
        events[t] = {"exposed": window(exposed, t), "next_15s_survivors": next_window}

    landmarks = {}
    for t in (225, 300, 375):
        survivors = [d for d in data if d["t"] >= t]
        exposed = by_time.get(t, [])
        ids = {id(d) for d in exposed}
        unexposed = [d for d in survivors if id(d) not in ids]
        landmarks[t] = {
            "all_preceding_15s": window(data, t - 15),
            "all_at_landmark_15s": window(data, t),
            "all_next_15s": window(data, t + 15),
            "spawn_at_landmark": window(exposed, t),
            "no_spawn_at_exact_second": window(unexposed, t),
        }
    # Standard director suppresses ordinary hordes around the three scheduled beats.
    # Restrict attribution to the protected schedule. Keep duplicate log seconds:
    # deferred waves can spawn in the same second and share a death outcome.
    beats = {225: [], 300: [], 375: []}
    for d in data:
        scheduled = [h for h in d["hordes"] if 225 <= h["t"] < 415]
        for nominal, h in zip(beats, scheduled):
            if h["hp"] > 0:
                beats[nominal].append((d, h["t"], scheduled))
    fixed = {}
    for nominal, observations in beats.items():
        deaths = sum(not d["win"] and 0 <= d["t"] - t < 15
                     for d, t, _ in observations)
        isolated = [(d, t) for d, t, seq in observations
                    if sum(abs(h["t"] - t) < 15 and h["hp"] > 0 for h in seq) == 1]
        fixed[nominal] = {
            "observed_before_415": risk(deaths, len(observations)),
            "spawn_second_median": describe([t for _, t, _ in observations]),
            "without_another_wave_within_15s": risk(
                sum(not d["win"] and 0 <= d["t"] - t < 15 for d, t in isolated), len(isolated)),
        }
    return {"clock_landmarks": landmarks, "actual_spawn_second": events,
            "ordered_fixed_waves_before_415": fixed}


def summarize(runs):
    data = list(runs.values())
    losses = [d for d in data if not d["win"]]
    bins = [sum(lo <= d["t"] < hi for d in losses)
            for lo, hi in [(0, 240), (240, 420), (420, 600), (600, float("inf"))]]
    middle = [d for d in losses if 240 <= d["t"] < 420]
    waves = []
    half_hp = []
    for d in middle:
        end = d["bot"]["end"]
        prior = [h["t"] for h in d["hordes"] if h["hp"] > 0 and h["t"] <= d["t"]]
        if prior and d["t"] - max(prior) < 15:
            waves.append(max(prior))
        samples = [v[0] for v in end["tl"] if v[1] >= d["maxhp"] * 0.5]
        if samples:
            half_hp.append(round(end["last15"]["t"] - max(samples), 1))

    windows = {}
    for t in (120, 210, 300, 360, 420, 480, 570, 600, 660):
        rows = []
        for d in data:
            curve = d["bot"]["curve"]
            for before, now in zip(curve, curve[1:]):
                if now["t"] == t and before["t"] == t - 30:
                    rows.append((now["lv"], now["enemies"], (now["outc"] - before["outc"]) / 30,
                                 now["taken"], sum(now["hsrc"].values())))
        fields = ("level", "enemies", "squad_dps", "taken_30s", "heal_30s")
        windows[t] = {"n": len(rows), **dict(zip(fields, map(describe, zip(*rows))))}
    return {
        "waves": wave_windows(data),
        "n": len(data), "wins": len(data) - len(losses), "losses_by_stage": bins,
        "low_hp_seconds_median": describe([d["bot"]["low_hp_s"] for d in data]),
        "win_seconds_after_600_median": describe([d["t"] - 600 for d in data if d["win"]]),
        "mid_losses_within_15s_of_wave_by_spawn_time": dict(sorted(Counter(waves).items())),
        "mid_losses_observed_at_half_hp": len(half_hp),
        "mid_half_hp_to_end_within_2s": sum(dt <= 2 for dt in half_hp),
        "mid_half_hp_to_end_median_seconds": describe(half_hp),
        "observed_windows": windows,
    }


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("files", type=Path, nargs="+", help="每个 JSON 单独汇总")
    parser.add_argument("--paired", action="store_true", help="两个同档 JSON 按开局/seed/placebo 配对")
    args = parser.parse_args()
    groups = [read_runs(path) for path in args.files]
    output = {str(path): summarize(runs) for path, runs in zip(args.files, groups)}
    if args.paired:
        if len(groups) != 2 or groups[0].keys() != groups[1].keys():
            parser.error("--paired 需要两个键集合相同的同档 JSON")
        a, b = groups
        outcomes = Counter((bool(a[k]["win"]), bool(b[k]["win"])) for k in a)
        output["both_win_both_lose_only_a_only_b"] = [
            outcomes[k] for k in ((True, True), (False, False), (True, False), (False, True))]
    print(json.dumps(output, ensure_ascii=False, indent=2))


if __name__ == "__main__":
    main()
