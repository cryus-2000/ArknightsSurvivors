// 显存估算（12-01，docs/50 §46）：只进测量副本（tools/perf_web.py），不进发布包。
// 钩 WebGL2 的贴图 / 渲染缓冲分配，按纹理对象记字节（每级 mip 宽 × 高 × 每像素字节；压缩格式按数据长度），删掉时减回。
// 引擎的 RENDER_TEXTURE_MEM_USED 只算它自己登记的贴图；这里是浏览器真正向 GPU 要的量，含渲染目标、后台缓冲、字体页、引擎内部贴图。
// 默认不装：每次切换贴图都要记一笔，每秒多出约 7 MB 垃圾，帧时和回收卡顿都会被它带高（docs/50 §54.34）。
// 要看显存时网址带 glmem=1（perf_web 见到 --memlog 会自己带上）
// window.__syGLMem() → {mb, n, rb, top: [[尺寸 格式, 张数, MB], …]}；perf_web 每 15 秒读一次写 PF GLMEM
(function () {
  if (!window.WebGL2RenderingContext || !/[?&]glmem=1(&|$)/.test(location.search)) return;
  var P = WebGL2RenderingContext.prototype, G = WebGL2RenderingContext;
  var BPP = {};
  BPP[G.RGBA8] = 4; BPP[G.RGBA] = 4; BPP[G.SRGB8_ALPHA8] = 4; BPP[G.RGB8] = 4; BPP[G.RGB] = 4; BPP[G.RGB10_A2] = 4;
  BPP[G.RGBA16F] = 8; BPP[G.RGB16F] = 8; BPP[G.R11F_G11F_B10F] = 4; BPP[G.RGBA32F] = 16; BPP[G.RGB32F] = 16;
  BPP[G.R8] = 1; BPP[G.RG8] = 2; BPP[G.R16F] = 2; BPP[G.RG16F] = 4; BPP[G.R32F] = 4; BPP[G.RG32F] = 8;
  BPP[G.LUMINANCE_ALPHA] = 2; BPP[G.LUMINANCE] = 1; BPP[G.ALPHA] = 1;
  BPP[G.DEPTH_COMPONENT16] = 2; BPP[G.DEPTH_COMPONENT24] = 4; BPP[G.DEPTH24_STENCIL8] = 4; BPP[G.DEPTH_COMPONENT32F] = 4; BPP[G.DEPTH32F_STENCIL8] = 8;
  var NAME = {};
  for (var k in G) { if (typeof G[k] === "number" && BPP[G[k]] && !NAME[G[k]]) NAME[G[k]] = k; }
  var live = new Map(), unit = 0, bound = {}, total = 0, rbTot = 0;
  function cur(gl, target) {
    if (target >= G.TEXTURE_CUBE_MAP_POSITIVE_X && target <= G.TEXTURE_CUBE_MAP_NEGATIVE_Z) target = G.TEXTURE_CUBE_MAP;
    return bound[unit + ":" + target];
  }
  function rec(t) { var r = live.get(t); if (!r) { r = { lv: {}, b: 0, w: 0, h: 0, f: 0, rb: false }; live.set(t, r); } return r; }
  function setLevel(t, level, face, w, h, bytes, f) {
    if (!t) return;
    var r = rec(t), key = level + "/" + face, old = r.lv[key] || 0;
    r.lv[key] = bytes; r.b += bytes - old; total += bytes - old;
    if (level === 0) { r.w = w; r.h = h; r.f = f; }
  }
  var oA = P.activeTexture;
  P.activeTexture = function (u) { unit = u; return oA.apply(this, arguments); };
  var oB = P.bindTexture;
  P.bindTexture = function (target, t) { bound[unit + ":" + target] = t; return oB.apply(this, arguments); };
  var oI = P.texImage2D;
  P.texImage2D = function (target, level, ifmt, a, b) {
    var w, h;   // 重载：(…, w, h, border, format, type, 数据[, 偏移]) 8–10 个参数；(…, format, type, 图像源) 6 个参数取源的宽高
    if (arguments.length >= 8) { w = a; h = b; }
    else { var src = arguments[arguments.length - 1]; w = src && (src.width || src.videoWidth) || 0; h = src && (src.height || src.videoHeight) || 0; }
    setLevel(cur(this, target), level, target, w, h, w * h * (BPP[ifmt] || 4), ifmt);
    return oI.apply(this, arguments);
  };
  var oS = P.texStorage2D;
  P.texStorage2D = function (target, levels, ifmt, w, h) {
    var t = cur(this, target), faces = target === G.TEXTURE_CUBE_MAP ? 6 : 1, bpp = BPP[ifmt] || 4;
    for (var l = 0; l < levels; l++) {
      var lw = Math.max(1, w >> l), lh = Math.max(1, h >> l);
      for (var fc = 0; fc < faces; fc++) setLevel(t, l, fc, lw, lh, lw * lh * bpp, ifmt);
    }
    return oS.apply(this, arguments);
  };
  var oC = P.compressedTexImage2D;
  P.compressedTexImage2D = function (target, level, ifmt, w, h, border, data) {
    var n = data && data.byteLength !== undefined ? data.byteLength : (typeof arguments[6] === "number" ? arguments[6] : 0);
    setLevel(cur(this, target), level, target, w, h, n, ifmt);
    return oC.apply(this, arguments);
  };
  var oD = P.deleteTexture;
  P.deleteTexture = function (t) { var r = live.get(t); if (r) { total -= r.b; live.delete(t); } return oD.apply(this, arguments); };
  var rbBound = null;
  var oBR = P.bindRenderbuffer;
  P.bindRenderbuffer = function (tg, rb) { rbBound = rb; return oBR.apply(this, arguments); };
  function rbSet(rb, w, h, ifmt, samples) {
    if (!rb) return;
    var r = rec(rb), n = w * h * (BPP[ifmt] || 4) * Math.max(1, samples || 0);
    total += n - r.b; rbTot += n - r.b; r.b = n; r.w = w; r.h = h; r.f = ifmt; r.rb = true;
  }
  var oRS = P.renderbufferStorage;
  P.renderbufferStorage = function (tg, ifmt, w, h) { rbSet(rbBound, w, h, ifmt, 1); return oRS.apply(this, arguments); };
  var oRM = P.renderbufferStorageMultisample;
  P.renderbufferStorageMultisample = function (tg, s, ifmt, w, h) { rbSet(rbBound, w, h, ifmt, s); return oRM.apply(this, arguments); };
  var oDR = P.deleteRenderbuffer;
  P.deleteRenderbuffer = function (rb) { var r = live.get(rb); if (r) { total -= r.b; rbTot -= r.b; live.delete(rb); } return oDR.apply(this, arguments); };
  // 画布自带的绘制缓冲（颜色 + 深度模板 + 多重采样）由浏览器直接分配，不经过上面的钩子：记下上下文属性，按画布像素估算
  // 只认游戏画布（#canvas）：GPU 名字探测、支持检测也会在临时画布上建上下文
  var oGC = HTMLCanvasElement.prototype.getContext, ctxAttr = null, ctxCanvas = null;
  HTMLCanvasElement.prototype.getContext = function (kind, attrs) {
    var c = oGC.apply(this, arguments);
    if (c && /webgl/.test(String(kind)) && this.id === "canvas" && ctxCanvas !== this) {
      ctxCanvas = this;
      try { ctxAttr = c.getContextAttributes(); console.log("PF GLCTX " + this.width + "x" + this.height + " " + JSON.stringify(ctxAttr)); } catch (e) {}
    }
    return c;
  };
  function drawBufMB() {
    if (!ctxCanvas || !ctxAttr) return 0;
    var px = ctxCanvas.width * ctxCanvas.height, per = 4 + (ctxAttr.depth || ctxAttr.stencil ? 4 : 0);
    return Math.round(px * per * (ctxAttr.antialias ? 4 : 1) / 104857.6) / 10;   // 多重采样按 4 倍估（浏览器常用值）
  }
  window.__syGLMem = function (topn) {
    var g = {};
    live.forEach(function (r) {
      var mips = Object.keys(r.lv).length > 1 ? "+mip" : "";
      var k = (r.rb ? "rb " : "") + r.w + "x" + r.h + " " + (NAME[r.f] || r.f) + mips;
      var e = g[k] || (g[k] = [k, 0, 0]); e[1]++; e[2] += r.b;
    });
    var a = Object.keys(g).map(function (k) { return g[k]; }).sort(function (x, y) { return y[2] - x[2]; }).slice(0, topn || 15);
    a.forEach(function (e) { e[2] = Math.round(e[2] / 104857.6) / 10; });

    return { mb: Math.round(total / 104857.6) / 10, n: live.size, rb: Math.round(rbTot / 104857.6) / 10, canvas: drawBufMB(), top: a };
  };
})();
