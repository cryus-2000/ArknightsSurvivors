#!/usr/bin/env bash
# Run through tools/gcp/batch.py; never run this batch on the user's PC.
set -uo pipefail
export GODOT_MAX_PROCS=3
mkdir -p "$OUT"
result=0
if [ "${1:-all}" != "text" ]; then
    python3 tools/check.py --changed 87149a00c --auto --jobs 3 > "$OUT/check.log" 2>&1 || result=1
fi
python3 - <<'PY' > "$OUT/clarity_text.log" 2>&1 || result=1
import sys, pathlib
sys.path.insert(0, 'tools')
import godot_runner as gr
game=str(pathlib.Path('game').resolve())
gr.ensure_imported(game)
out,err,timeout=gr.run_godot([gr.find_godot(),'--headless','--audio-driver','Dummy','--path',game,'res://tests/clarity_text_test.tscn','--','--regression'],120)
print(out); print(err)
assert not timeout and not gr.script_errors(out,err) and 'CLARITY_TEXT_PASS' in out
PY
if [ "${1:-all}" != "text" ]; then
    python3 tools/trace_base.py 13 texas 660 --ref 87149a00c --here --extra='--squad=exusiai,lappland --nodeath --relics=1 --bal=render/clarity_bloom=1 --bal=render/clarity_text=1' > "$OUT/trace.log" 2>&1 || result=1
fi
if [ -f build/check/last_quick.json ]; then cp build/check/last_quick.json "$OUT/check_summary.json"; fi
printf '{"exit_code":%s}\n' "$result" > "$OUT/result.json"
exit "$result"
