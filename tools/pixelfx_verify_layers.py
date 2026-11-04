"""Verify delivered core/deco alignment, teammate cores and exact low sampling."""
import argparse
import json
import math
import re
from pathlib import Path

from PIL import Image


def verify(root, operator):
    targets = json.loads((root / f"tools/pixelfx_fx/targets_{operator}_ul.json").read_text(encoding="utf-8-sig"))
    art = (root / "game/scripts/art.gd").read_text(encoding="utf-8-sig")
    totals = {"full_bytes": 0, "low_bytes": 0, "full_count": 0, "low_count": 0}

    def read(name):
        path = root / "game/art/fx" / (name + ".png")
        matches = re.findall(r'"' + re.escape(name) + r'":\s*\[(\d+),\s*([\d.]+)\]', art)
        assert len(matches) == 1, f"{name}: expected one frame registration"
        count, fps = int(matches[0][0]), float(matches[0][1])
        with Image.open(path) as source:
            assert source.mode == "P", f"{name}: expected palette PNG"
            im = source.convert("RGBA")
        assert count > 0 and fps > 0 and im.width % count == 0, f"{name}: invalid layout"
        assert "process/fix_alpha_border=false" in Path(str(path) + ".import").read_text(), f"{name}: alpha border setting"
        return im, (im.width // count, im.height, count, fps), path.stat().st_size

    for name, spec in targets.items():
        if name.startswith("_"):
            continue
        assert spec.get("layers"), f"{name}: missing layers flag"
        core, layout, size = read(name)
        deco, deco_layout, deco_size = read(name + "_deco")
        assert layout == deco_layout, f"{name}: core/deco timeline or canvas mismatch"
        totals["full_bytes"] += size + deco_size
        totals["full_count"] += 2
        if name.endswith("_tm"):
            leader, leader_layout, _ = read(name[:-3])
            assert layout == leader_layout and core.tobytes() == leader.tobytes(), f"{name}: teammate core differs"
        if not spec.get("lo"):
            continue
        for suffix, full in [("", core), ("_deco", deco)]:
            low, low_layout, low_size = read(name + suffix + "_lo")
            w, h, n, fps = layout
            indices = [min(n - 1, int(i * fps / 15 + 0.5)) for i in range(math.ceil(n / fps * 15))]
            assert low_layout == (w, h, len(indices), 15), f"{name}{suffix}: low layout mismatch"
            for i, source in enumerate(indices):
                a = low.crop((i * w, 0, (i + 1) * w, h))
                b = full.crop((source * w, 0, (source + 1) * w, h))
                assert a.tobytes() == b.tobytes(), f"{name}{suffix}: low frame {i} differs from source {source}"
            totals["low_bytes"] += low_size
            totals["low_count"] += 1
    # Growth rule 11-03 supersedes the earlier two-tier asset budgets.
    # This verifier checks layer integrity, not elite-form design approval.
    assert totals["full_bytes"] <= 900 * 1024, totals
    assert totals["low_bytes"] <= 300 * 1024, totals
    return totals


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("operator")
    parser.add_argument("--root", type=Path, default=Path(__file__).resolve().parents[1])
    args = parser.parse_args()
    print(json.dumps(verify(args.root, args.operator), indent=2))
