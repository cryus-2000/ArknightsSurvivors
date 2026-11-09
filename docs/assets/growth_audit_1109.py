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
        prior = [h["t"] for h in d["hordes"] if h["t"] <= d["t"]]
        if prior and d["t"] - max(prior) <= 15:
            waves.append(max(prior))
        samples = [v[0] for v in end["tl"] if v[1] >= d["maxhp"] * 0.5]
        if samples:
            half_hp.append(end["t"] - max(samples))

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
