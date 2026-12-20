"""Patch a Godot 4.7.x source tree's platform/web/detect.py for an old-WebView compat template.

Target: Chrome 83-class Android WebView (no WASM SIMD / no WASM exception handling / no WASM BigInt).
See docs/22_mobile_web.md section 「旧内核兼容模板评估（12-04）」.

Usage:  python tools/web_compat_patch.py F:/webcompat/godot-4.7.2
Then:   scons platform=web target=template_release threads=no wasm_simd=no production=yes
Idempotent: re-running on an already patched tree is a no-op.
"""
import sys
from pathlib import Path

REPL = [
    # BigInt <-> i64 integration needs Chrome 85; fall back to legalized i64 (pairs of i32).
    ('env.Append(LINKFLAGS=["-sWASM_BIGINT"])',
     'env.Append(LINKFLAGS=["-sWASM_BIGINT=0", "-sMIN_CHROME_VERSION=80", "-sMIN_SAFARI_VERSION=150000", "-sMIN_FIREFOX_VERSION=79"])'),
    # setjmp/longjmp via JS (invoke_* wrappers) instead of wasm exception handling (Chrome 95).
    ("""env.Append(CCFLAGS=["-sSUPPORT_LONGJMP='wasm'"])""",
     """env.Append(CCFLAGS=["-sSUPPORT_LONGJMP='emscripten'"])"""),
    ("""env.Append(LINKFLAGS=["-sSUPPORT_LONGJMP='wasm'"])""",
     """env.Append(LINKFLAGS=["-sSUPPORT_LONGJMP='emscripten'"])"""),
    # HEAP64/HEAPU64 are BigInt64Array views; not available without WASM_BIGINT.
    ('for heap_size in [8, 16, 32, 64]', 'for heap_size in [8, 16, 32]'),
]

# Emscripten getValue/setValue(ptr, 'i64') abort without WASM_BIGINT (JavaScriptBridge variant2js / js2variant use them):
# read / write the two i32 halves instead (exact up to 2^53, same range JS numbers had before).
RUNTIME_REPL = [
    ("""		getHeapValue: function (p_ptr, p_type) {
			return getValue(p_ptr, p_type);
		},""",
     """		getHeapValue: function (p_ptr, p_type) {
			if (p_type === 'i64') {
				return HEAPU32[p_ptr >> 2] + HEAP32[(p_ptr + 4) >> 2] * 4294967296;
			}
			return getValue(p_ptr, p_type);
		},"""),
    ("""		setHeapValue: function (p_ptr, p_value, p_type) {
			setValue(p_ptr, p_value, p_type);
		},""",
     """		setHeapValue: function (p_ptr, p_value, p_type) {
			if (p_type === 'i64') {
				const v = Math.trunc(Number(p_value));
				HEAP32[p_ptr >> 2] = v >>> 0;
				HEAP32[(p_ptr + 4) >> 2] = Math.floor(v / 4294967296);
				return;
			}
			setValue(p_ptr, p_value, p_type);
		},"""),
]


def patch(p, repl):
    s = p.read_bytes().decode("utf-8")
    nl = "\r\n" if "\r\n" in s else "\n"   # keep the checkout's line endings
    s = s.replace("\r\n", "\n")
    changed = 0
    for a, b in repl:
        if b in s:
            continue
        if a not in s:
            sys.exit(f"pattern not found: {a}")
        s = s.replace(a, b)
        changed += 1
    p.write_bytes(s.replace("\n", nl).encode("utf-8"))
    print(f"patched {p}: {changed} change(s)")


def main():
    root = Path(sys.argv[1])
    patch(root / "platform/web/detect.py", REPL)
    patch(root / "platform/web/js/libs/library_godot_runtime.js", RUNTIME_REPL)


if __name__ == "__main__":
    main()
