"""旧内核兼容引擎的打包原型（docs/22「旧内核兼容模板评估（12-04）」）：不改发布流程，只在一份已导出的网页 / Toy 包副本上加兼容引擎。

  python tools/web_compat_pkg.py <已导出的网页包目录> <兼容模板 .web_zip 目录> <输出目录> [--zip]

做的事（全在输出目录里，源目录只读）：
  1. 兼容 wasm（tools/web_compat_patch.py 编出的模板）按发布包同样的 LZMA 20 MiB 分片，命名 index_compat.NN.wasm，清单加 "index_compat.wasm"；
  2. 兼容 index.js（同样过 engine_patch）存为 index_compat.js；音频 worklet 两版逐字节相同，共用；
  3. 加载器（内联在 index.html）：内核检查只缺 SIMD / wasm 异常 / BigInt / ES2021 语法时，改下兼容 wasm、用 index_compat.js；
     新内核仍下官方 wasm（不多下一个字节）；网址 ?forcecompat=1 让新内核也走兼容引擎（测试用）；
  4. <script src="index.js"> 改成按上一步的结果 document.write 出 index.js / index_compat.js（解析期同步插入，时序同原来）。
--zip：按 Toy 规则打 zip 并报大小（同 export_web.make_toy_zip，只是不因超 50 MB 退出）。
--initmem=<MB>：兼容 wasm 一开局就要这么多内存（改 wasm 内存段初始页数），给 32 位老 WebView 免掉中途扩容（docs/22）。
--music=<目录>：用该目录的 music_*.m4a 换掉包里同名配乐（评估配乐降档用，如 web_music._encode_all 按 TOY_TIERS["B"] 编出的一份；文件名须一一对应）。
"""
import json, os, re, shutil, sys, zipfile

TOOLS = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, TOOLS)
sys.path.insert(0, os.path.join(TOOLS, "web"))
import export_web as ew
import engine_patch

SWAP = r"""
  // 旧内核兼容引擎（原型，docs/22「旧内核兼容模板评估」）：只缺这几项时改下兼容 wasm（无 SIMD / JS 实现 longjmp / i64 拆成两个 i32）
  (function () {
    var OK = ['WASM SIMD', T('WASM 异常处理'), 'WASM BigInt', T('ES2021 语法'), 'BigInt64Array'];
    var force = /[?&]forcecompat=1/.test(location.search);
    if (M['index_compat.wasm'] && (force || (compat.length && compat.every(function (x) { return OK.indexOf(x) >= 0; })))) {
      window.__syOldCore = force ? 'force' : compat.join(',');
      M['index.wasm'] = M['index_compat.wasm'];
      compat = [];
    }
    delete M['index_compat.wasm'];
    total = 0;
    Object.keys(M).forEach(function (k) { M[k].parts.forEach(function (p) { total += p[1]; }); });
    if (window.__syOldCore && !/[?&]nofbfix=1/.test(location.search)) fbFix();
  })();
  // Chrome 83 级 WebGL2 的反馈环检查（12-04 实测）：帧缓冲的附着纹理只要还绑在任一纹理单元上就判反馈环、整次绘制作废（GL_INVALID_OPERATION，
  // 画面全黑）；新版只查当前着色器真正采样的单元。Godot 会留着旧绑定，所以只在兼容引擎上：每次绘制前把「绑在某单元上、又是当前绘制帧缓冲附着」的纹理解绑。
  // 新内核上这些纹理本来就没被采样（新版不报错），解绑不改画面。装在 gl_state.js 的 getContext 包装之外（这里的调用经过它的记账）。
  function fbFix() {
    var orig = HTMLCanvasElement.prototype.getContext;
    HTMLCanvasElement.prototype.getContext = function (type, attrs) {
      var gl = orig.call(this, type, attrs);
      if (!gl || type !== 'webgl2' || gl.__syFb) return gl;
      gl.__syFb = 1;
      var unit = 0, bound = {}, drawFb = null, readFb = null, att = new Map(), info = new Map(), dims = new Map(), nCopy = 0, nUnb = 0;
      var at = gl.activeTexture, bt = gl.bindTexture, bf = gl.bindFramebuffer, ft = gl.framebufferTexture2D, fl = gl.framebufferTextureLayer, tp = gl.texParameteri;
      var tst = gl.texStorage2D, tim = gl.texImage2D;
      var T2 = gl.TEXTURE_2D, BASE = gl.TEXTURE_BASE_LEVEL, MAX = gl.TEXTURE_MAX_LEVEL, MIN = gl.TEXTURE_MIN_FILTER;
      var tmpFb = gl.createFramebuffer(), scratch = {};
      gl.activeTexture = function (u) { unit = u - gl.TEXTURE0; return at.call(gl, u); };
      gl.bindTexture = function (t, x) { (bound[unit] || (bound[unit] = {}))[t] = x; return bt.call(gl, t, x); };
      gl.bindFramebuffer = function (t, f) {
        if (t === gl.FRAMEBUFFER || t === gl.DRAW_FRAMEBUFFER) drawFb = f;
        if (t === gl.FRAMEBUFFER || t === gl.READ_FRAMEBUFFER) readFb = f;
        return bf.call(gl, t, f);
      };
      gl.texParameteri = function (t, p, v) {   // 记下每个纹理的 BASE / MAX 级与缩小过滤（判断这次绘制实际采样哪些级）
        var x = (bound[unit] || {})[t];
        if (x && (p === BASE || p === MAX || p === MIN)) { var o = info.get(x); if (!o) { o = {}; info.set(x, o); } o[p] = v; }
        return tp.call(gl, t, p, v);
      };
      gl.texStorage2D = function (t, lv, f, w, h) { var x = (bound[unit] || {})[t]; if (x && t === T2) dims.set(x, [f, w, h]); return tst.apply(gl, arguments); };
      gl.texImage2D = function (t, l, f, w, h) { var x = (bound[unit] || {})[t]; if (x && t === T2 && l === 0 && typeof w === 'number' && arguments.length >= 9) dims.set(x, [f, w, h]); return tim.apply(gl, arguments); };
      function rec(t, a, tex, lvl, tt) {
        var fb = t === gl.READ_FRAMEBUFFER ? null : drawFb;   // 只关心绘制帧缓冲
        if (!fb) return;
        var m = att.get(fb); if (!m) { m = {}; att.set(fb, m); }
        m[a] = tex ? [tex, lvl | 0, tt] : null;
      }
      gl.framebufferTexture2D = function (t, a, tt, tex, l) { rec(t, a, tex, l, tt === T2 ? T2 : 0); return ft.call(gl, t, a, tt, tex, l); };
      gl.framebufferTextureLayer = function (t, a, tex, l, ly) { rec(t, a, tex, l, 0); return fl.call(gl, t, a, tex, l, ly); };
      // 把 tex 的第 lv 级拷进同格式同尺寸的临时纹理（按 格式×宽×高 复用），返回临时纹理；拿不到尺寸 / 格式返回 null
      function copyLevel(tex, lv, mf) {
        var d = dims.get(tex); if (!d) return null;
        var w = Math.max(1, d[1] >> lv), h = Math.max(1, d[2] >> lv), key = d[0] + ':' + w + 'x' + h;
        var s = scratch[key];
        if (!s) {
          s = scratch[key] = gl.createTexture();
          bt.call(gl, T2, s);
          tst.call(gl, T2, 1, d[0], w, h);
          tp.call(gl, T2, gl.TEXTURE_WRAP_S, gl.CLAMP_TO_EDGE); tp.call(gl, T2, gl.TEXTURE_WRAP_T, gl.CLAMP_TO_EDGE);
          tp.call(gl, T2, gl.TEXTURE_MAG_FILTER, gl.LINEAR);
        }
        bt.call(gl, T2, s);
        tp.call(gl, T2, MIN, mf);
        bf.call(gl, gl.READ_FRAMEBUFFER, tmpFb);
        ft.call(gl, gl.READ_FRAMEBUFFER, gl.COLOR_ATTACHMENT0, T2, tex, lv);
        gl.copyTexSubImage2D(T2, 0, 0, 0, 0, 0, w, h);
        bf.call(gl, gl.READ_FRAMEBUFFER, readFb);
        bt.call(gl, T2, (bound[unit] || {})[T2] || null);
        nCopy++;
        return s;
      }
      // 返回撤销表 [单元, 目标, 原纹理]：绘制后原样绑回（Godot 自己记着绑定状态，不能真的改掉）
      function fix() {
        if (!drawFb) return null;
        var m = att.get(drawFb); if (!m) return null;
        var undo = null;
        for (var a in m) {
          var e = m[a]; if (!e) continue;
          var tex = e[0], lvl = e[1], units = [];
          for (var u in bound) { var b = bound[u]; for (var t in b) if (b[t] === tex) units.push([+u, +t]); }
          if (!units.length) continue;
          var o = info.get(tex) || {}, base = o[BASE] | 0, max = o[MAX] === undefined ? 1000 : o[MAX];
          var mf = o[MIN] === undefined ? gl.NEAREST_MIPMAP_LINEAR : o[MIN];
          var mip = mf !== gl.NEAREST && mf !== gl.LINEAR;
          var rep = null;
          // 生成 mip 链（Godot 屏幕纹理 / 模糊）：写第 L 级、读同一纹理的 BASE 级，过滤不带 mip → 实际只采样 BASE 级（合法）。
          // Chrome 83 按 [BASE, MAX] 整段判反馈环、整次绘制作废 → 先把 BASE 级拷进临时纹理，这次绘制改采样它
          if (e[2] === T2 && !mip && base !== lvl && lvl >= base && lvl <= max) rep = copyLevel(tex, base, mf);
          for (var i = 0; i < units.length; i++) {   // 其余（当前着色器没采样的旧绑定）：临时解绑
            at.call(gl, gl.TEXTURE0 + units[i][0]); bt.call(gl, units[i][1], units[i][1] === T2 ? rep : null);
            if (!rep) nUnb++;
            (undo || (undo = [])).push([units[i][0], units[i][1], tex]);
          }
          at.call(gl, gl.TEXTURE0 + unit);
        }
        return undo;
      }
      function restore(undo) {
        for (var i = 0; i < undo.length; i++) { at.call(gl, gl.TEXTURE0 + undo[i][0]); bt.call(gl, undo[i][1], undo[i][2]); }
        at.call(gl, gl.TEXTURE0 + unit);
      }
      ['drawArrays', 'drawElements', 'drawArraysInstanced', 'drawElementsInstanced', 'drawRangeElements'].forEach(function (k) {
        var o = gl[k]; if (!o) return;
        gl[k] = function () { var undo = fix(), r = o.apply(gl, arguments); if (undo) restore(undo); return r; };
      });
      window.__syFbFix = function () { return { copy: nCopy, unbind: nUnb, scratch: Object.keys(scratch).length }; };
      return gl;
    };
  }
  window.__syCompat = compat;"""

TAG = '<script src="index.js"></script>'
TAG_NEW = ('<script>document.write(\'<script src="\' + (window.__syOldCore ? \'index_compat.js\' : \'index.js\') + \'"><\\/script>\');'
           'window.__syEngineJs = window.__syOldCore ? "compat" : "official";</script>')


def _leb(b, i):
    r = sh = 0
    while True:
        x = b[i]; i += 1; r |= (x & 0x7F) << sh; sh += 7
        if x < 0x80:
            return r, i


def _uleb(v):
    o = bytearray()
    while True:
        x = v & 0x7F; v >>= 7
        o.append(x | (0x80 if v else 0))
        if not v:
            return bytes(o)


def set_initial_memory(path, mb):
    """改 wasm 内存段（模块自己定义、导出给 JS）的初始页数：一开局就要 mb MB，不再边跑边扩。
    32 位浏览器进程（安卓 Chrome / WebView 83 多是 32 位）每次扩容都要找一整块新的连续地址，模拟器实测扩到 115–138 MB 就失败，
    malloc 返回空、随后 function signature mismatch（docs/22）。上限不动。返回 (旧页数, 新页数)"""
    b = open(path, "rb").read()
    i = 8
    while i < len(b):
        sid = b[i]
        sz, j = _leb(b, i + 1)
        if sid == 5:
            n, k = _leb(b, j)
            assert n == 1, "内存段不止一块"
            fl = b[k]
            mn, k2 = _leb(b, k + 1)
            body = bytes([1, fl]) + _uleb(mb * 16) + b[k2:j + sz]   # 1 MB = 16 页（64 KiB）
            open(path, "wb").write(b[:i] + bytes([5]) + _uleb(len(body)) + body + b[j + sz:])
            return mn, mb * 16
        i = j + sz
    raise SystemExit("wasm 里没有内存段（内存改成导入了？那要改 JS 里的 INITIAL_MEMORY）")


def main():
    src, tpl, out = sys.argv[1], sys.argv[2], sys.argv[3]
    shutil.rmtree(out, ignore_errors=True)
    shutil.copytree(src, out)
    toy = os.path.exists(os.path.join(out, "index.00.wasm"))
    shutil.copy2(os.path.join(tpl, "godot.wasm"), os.path.join(out, "index_compat.wasm"))
    im = [int(x.split("=", 1)[1]) for x in sys.argv if x.startswith("--initmem=")]
    if im:
        print("兼容 wasm 初始内存 %d → %d 页（%d MB）" % (set_initial_memory(os.path.join(out, "index_compat.wasm"), im[0]) + (im[0],)))
    ew.TYPES["index_compat.wasm"] = "application/wasm"
    m = ew.split(out, "index_compat.wasm", 20 * 1048576, toy, "lzma")
    shutil.copy2(os.path.join(tpl, "godot.js"), os.path.join(out, "index_compat.js"))
    engine_patch.patch_index_js(os.path.join(out, "index_compat.js"))
    hp = os.path.join(out, "index.html")
    html = open(hp, encoding="utf-8").read()
    mm = re.search(r'var M = (\{"index\.pck".*?\});\n', html)
    assert mm, "找不到加载器清单 var M = {...}"
    man = json.loads(mm.group(1))
    man["index_compat.wasm"] = m
    html = html[:mm.start(1)] + json.dumps(man, separators=(",", ":")) + html[mm.end(1):]
    assert html.count("  window.__syCompat = compat;") == 1 and html.count(TAG) == 1, "加载器 / 引擎脚本标签锚点变了"
    html = html.replace("  window.__syCompat = compat;", SWAP, 1).replace(TAG, TAG_NEW, 1)
    open(hp, "w", encoding="utf-8", newline="\n").write(html)
    extra = sum(p[1] for p in m["parts"]) + os.path.getsize(os.path.join(out, "index_compat.js"))
    print("兼容 wasm %.2f MB → LZMA %d 片 %.2f MB；index_compat.js %.2f MB" % (m["size"] / 1e6, len(m["parts"]), sum(p[1] for p in m["parts"]) / 1e6, os.path.getsize(os.path.join(out, "index_compat.js")) / 1e6))
    mus = [x.split("=", 1)[1] for x in sys.argv if x.startswith("--music=")]
    if mus:
        have = sorted(f for f in os.listdir(out) if f.startswith("music_") and f.endswith(".m4a"))
        new = sorted(f for f in os.listdir(mus[0]) if f.startswith("music_") and f.endswith(".m4a"))
        assert have == new, "配乐文件名对不上：%s" % sorted(set(have) ^ set(new))
        before = sum(os.path.getsize(os.path.join(out, f)) for f in have)
        for f in new:
            shutil.copyfile(os.path.join(mus[0], f), os.path.join(out, f))
        print("配乐换成 %s：%.2f → %.2f MB" % (mus[0], before / 1e6, sum(os.path.getsize(os.path.join(out, f)) for f in new) / 1e6))
    if "--zip" in sys.argv:
        z = out.rstrip("/\\") + ".zip"
        files = sorted(f for f in os.listdir(out) if os.path.isfile(os.path.join(out, f)))
        with zipfile.ZipFile(z, "w", zipfile.ZIP_DEFLATED, compresslevel=6) as zf:
            for f in files:
                stored = f.endswith(ew.TOY_GZ_EXT) and f not in ("index.pck", "index.wasm")
                zf.write(os.path.join(out, f), f, compress_type=zipfile.ZIP_STORED if stored else zipfile.ZIP_DEFLATED)
        print("Toy zip：%s  %.2f MB（上限 %.0f MB）" % (z, os.path.getsize(z) / 1e6, ew.TOY_LIMIT / 1e6))


if __name__ == "__main__":
    main()
