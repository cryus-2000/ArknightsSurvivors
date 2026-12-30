"""网页导出后给引擎 JS（index.js）打的小补丁（docs/50 §40）。发布包（tools/export_web.py）与测量副本（tools/perf_web.py）共用。

1. window.__syAudioFree(id)：释放一条网页样本（引擎把每段音频整段解码成 AudioBuffer 留在 GodotAudio.samples 里，
   脚本没有注销接口；sfx.gd 切曲后按流的 instance id 调这个，释放后引擎认为没注册，下次播放会重新解码注册）。
   挂在第一次建样本时（Sample.create 里），那时 GodotAudio 已经就绪。
2. 主包少两份拷贝（11-08 docs/319 §10）：引擎把 index.pck 下载成 ArrayBuffer（Response.arrayBuffer() 又拼一份），
   再 FS.writeFile(new Uint8Array(buf)) 让 MEMFS slice 出第三份常驻。改成：分片加载器（loader.js）在 Response 上挂 __syBuf，
   引擎直接拿这块；MEMFS 用 canOwn 直接持有它，不再 slice。启动峰值从 3 份主包降到 1 份，常驻仍是 1 份（引擎要从 MEMFS 读资源）。
4. 样本注册记录：每次注册网页样本记 [秒, 时长秒, 当时堆容量 MB] 到 window.__syAudioRegs（只读，测量用）。
8. window.__syMaxDpr：画布像素比上限（手机省电出图，§20）。
7. window.__syLiveMB()：测量用，堆里实际在用的 MB（容量 − 1 MB 块能放下的空闲）；__syNoGrow 置位时堆增长直接失败。
6. window.__syFsSync()：把 user://（IDBFS）立刻写回 IndexedDB，返回 Promise（引擎自己的同步在进行中就先等它）。
   手机网页局与局之间整页重载（core/run_reload.gd，docs/319 §14）重载前等它，存档一定落盘。
9. GL 编号回收（11-11 docs/332 §4，iPhone 重编队终局闪退）：emscripten 的 GL 对象表（buffers / textures / framebuffers / vaos / syncs …）
   共用一个只增不减的编号计数器，每要一个新编号就把这张表补长到计数器那么大；Godot 每帧建 / 删画布顶点缓冲与同步对象，
   一局下来计数器到两百多万，五六张表各 17 MB 的空槽常驻 JS 堆（网页仿真强制 GC 后 9.7 → 100 MB，台阶式上涨，iOS 报告看不到这一栏）。
   改成删掉的编号按表回收（每张表一个空闲栈，glGen* 先从栈里取），新编号仍走共用计数器，跨表唯一不变；着色器 / 程序表不回收（GL 里两者同一命名空间）。
   window.__syGLN() 返回 [计数器, 五张表总槽数]（crash_box 高频采样读）。
10. 游戏画布不要深度缓冲（12-01 docs/50 §46）：Godot 建 WebGL 上下文时用 emscripten 的缺省属性，depth = true，浏览器给画布多分配
   一份与画布同大的深度缓冲（iPhone 2532×1170 约 11 MB，颜色 + 深度共 23 MB）。Godot 兼容渲染器先画进自己的渲染目标（自带深度模板），
   最后才拷到画布，画布的深度从来不用。改成 depth:false；window.__syGLDepth === 1 时照旧要深度（测量页 ?gldepth=1 对照用）。
12. 声音播到哪了改成要用时现算（12-30 docs/50 §54.34）：引擎给每个正在响的样本接一个「位置汇报」音频处理器，每 128 个采样就往主线程发一条消息
   （后期 8 个声音同时响 = 每秒约 3000 条），全是主线程的零活和垃圾，本作只有测试读这个位置。改成不接处理器，读的时候用音频时钟减开播时刻。
13. 不到 1 秒的循环样本用浏览器自带的循环（12-30 同上）：引擎原来等「播完」事件再重建整串音频节点重播；出包配乐的 0.1 秒静音占位
   十几条同时循环 = 每秒重建约 140 次。1 秒以上的循环照旧。
3. WASM 堆增长记录：每次 emscripten_resize_heap 记 [秒, 原容量 MB, 请求 MB, 阶段, 调用栈（只在 window.__syGrowStack 时，--memlive 打开；docs/50 §51）] 到 window.__syWasmGrows（崩溃前快照 / --memlog 读；阶段 = window.__syPhase，游戏在开机 / 标题 / 建局各段写）。
"""
import re

ANCHOR = "GodotAudio.samples.set(params.id,sample);"
LEGACY_INJECT = ("if(!window.__syAudioFree){window.__syAudioFree=function(id){const s=GodotAudio.Sample.getSampleOrNull(String(id));if(s){s.clear();}};"
          "window.__syAudioMB=function(){let b=0;for(const [k,s] of GodotAudio.samples){const a=s._audioBuffer;if(a){b+=a.length*a.numberOfChannels*4;}}return b/1048576;};}")
# AudioBuffer is immutable during playback; each source keeps its own cursor, pitch and bus.
# Godot 4.7.2 otherwise duplicates the entire PCM on every play / loop / resume.
COPY = "getAudioBuffer(){return this._duplicateAudioBuffer()}"
SHARE = "getAudioBuffer(){return this._audioBuffer}"
INJECT = ("if(!window.__syAudioFree){window.__syAudioFree=function(id){id=String(id);"
          "for(const n of GodotAudio.sampleNodes.values()){if(n.streamObjectId===id)return false;}"
          "const s=GodotAudio.Sample.getSampleOrNull(id);if(s)s.clear();return true;};"
          "window.__syAudioMB=function(){const buffers=new Set;"
          "for(const s of GodotAudio.samples.values()){if(s._audioBuffer)buffers.add(s._audioBuffer);}"
          "for(const n of GodotAudio.sampleNodes.values()){if(n._source&&n._source.buffer)buffers.add(n._source.buffer);}"
          "let b=0;for(const a of buffers){b+=a.length*a.numberOfChannels*4;}return b/1048576;};}")


FS_COPY = "FS.writeFile(path,new Uint8Array(buffer))}"
FS_OWN = "FS.writeFile(path,new Uint8Array(buffer),{canOwn:true})}"
FETCH_A = "const tr = getTrackedResponse(response, tracker[file]);"
FETCH_B = ("if (!raw && response.__syBuf) { const n = response.__syBuf.byteLength; tracker[file].total = n; tracker[file].loaded = n; "
           "tracker[file].done = true; return Promise.resolve(response.__syBuf); } " + FETCH_A)
GROW_A = "var _emscripten_resize_heap=requestedSize=>{"
# 5. 注册样本时引擎先把 WASM 堆里的左右声道各 new Float32Array 拷一份再 copyToChannel（无线程版堆不是 SharedArrayBuffer，
#    copyToChannel 直接收堆视图即可）：200 秒一首在 24 kHz 下是 2 × 18 MB 的 JS 临时拷贝，换曲那一刻正好叠在新旧两首上（docs/319 §10）
CH_A = "audioBuffer.copyToChannel(new Float32Array(subLeft),0,0);audioBuffer.copyToChannel(new Float32Array(subRight),1,0);"
CH_B = ("if(typeof SharedArrayBuffer!=='undefined'&&HEAPF32.buffer instanceof SharedArrayBuffer){" + CH_A + "}"
        "else{audioBuffer.copyToChannel(subLeft,0,0);audioBuffer.copyToChannel(subRight,1,0);}")
REG_A = "const audioBuffer=GodotAudio.ctx.createBuffer(numberOfChannels,framesTotal,sampleRate);"
REG_B = ("(window.__syAudioRegs=window.__syAudioRegs||[]).push([Math.round(performance.now()/1000),Math.round(framesTotal/sampleRate),HEAPU8.length>>>20]);" + REG_A)
# 8. 画布像素比上限（docs/319 §20 A，11-09）：window.__syMaxDpr > 0 时画布按 min(设备像素比, 上限) 出图（手机 3 倍 → 2 倍，像素少 56%），
#    浏览器把画布放大到满屏；游戏里改了上限后派一次 resize 就生效（settings.gd apply_max_dpr）
DPR_A = "getPixelRatio:function(){return GodotDisplayScreen.hidpi?window.devicePixelRatio||1:1}"
DPR_B = ("getPixelRatio:function(){var r=GodotDisplayScreen.hidpi?window.devicePixelRatio||1:1;"
         "return window.__syMaxDpr>0?Math.min(r,window.__syMaxDpr):r}")
FSS_A = "_syncing:false,_mount_points:[],"
FSS_B = ("_syncing:false,_syFs:(window.__syFsSync=function(){return Promise.resolve(GodotOS._fs_sync_promise).catch(function(){})"
         ".then(function(){return GodotFS._idbfs?GodotFS.sync():null})}),"
         # 7. 测量用：堆里现在实际在用多少（WASM 容量只涨不缩，看不出谁在占）。暂时禁止增长，按 1 MB 一块 malloc 到失败，
         #    能放下的块数 ≈ 容量里的空闲；容量 − 空闲 ≈ 在用（含 < 1 MB 的碎片）。随即全部 free。只在 --memlog 下由 frame_rec / art.mark 调
         "_syLive:(window.__syLiveMB=function(){var p=[],c=HEAPU8.length>>>20;window.__syNoGrow=1;try{for(var i=0;i<4096;i++){var a=_malloc(1048576);if(!a)break;p.push(a)}}"
         "finally{window.__syNoGrow=0}for(var j=0;j<p.length;j++)_free(p[j]);return c-p.length}),_mount_points:[],")
GROW_B = GROW_A + "if(window.__syNoGrow)return false;(window.__syWasmGrows=window.__syWasmGrows||[]).push([Math.round(performance.now()/1000),HEAPU8.length>>>20,(requestedSize>>>0)>>>20,String(window.__syPhase||''),window.__syGrowStack?String(new Error().stack).slice(0,4000):'']);"   # 第 4 项：当时的阶段（crash_box.phase 写）


DEPTH_A = "depth:!!HEAP8[attributes+1],"
DEPTH_B = "depth:window.__syGLDepth===1&&!!HEAP8[attributes+1],"
GLID_A = "getNewId:table=>{var ret=GL.counter++;for(var i=table.length;i<ret;i++){table[i]=null}return ret}"
GLID_B = "getNewId:table=>{var f=table.__syFree;if(f&&f.length)return f.pop();var ret=GL.counter++;for(var i=table.length;i<ret;i++){table[i]=null}return ret}"
GLN_A = "counter:1,"
GLN_B = ("counter:1,_syN:(window.__syGLN=function(){var n=0;for(var k of ['buffers','textures','framebuffers','vaos','syncs']){n+=(GL[k]||[]).length}"
         "return [GL.counter,n]}),")
POS_A = "this._source.connect(this.getPositionWorklet());if(start){this.start()}"
POS_B = "if(start){this.start()}"
POSR_A = "getPlaybackPosition(){return this._playbackPosition}"
POSR_B = ("getPlaybackPosition(){if(!this.isStarted||this._source==null)return this._playbackPosition;"
          "return (this.offset||0)+(this.isPaused?this.pauseTime:GodotAudio.ctx.currentTime-this._sourceStartTime)}")
LOOP_A = "_addEndedListener(){if(this._onended!=null){"
LOOP_B = ("_addEndedListener(){if(this.getSample().loopMode===\"forward\"&&this._source.buffer&&this._source.buffer.duration<1){this._source.loop=true;return}"
          "if(this._onended!=null){")
# 11. 拆掉引擎自带的文字输入（12-23，docs/99）：输入法的隐藏可编辑块、手机虚拟键盘的 input / textarea（连密码、邮箱类型都有）、
#     标准输入的浏览器弹窗。本作没有打字的地方，html/experimental_virtual_keyboard 也是关的；Toy 审核见到输入框就要求接玩家输入内容检测。
#     这两个对象的其余函数开头都判了空（ime == null / !textinput），不建元素就什么也不做。每项 = (开头, 结尾)，中间清空。
TEXT_IN = [("init:function(ime_cb,key_cb,code,key){", "},clear:function(){if(GodotIME.ime==null)"),
           ("init:function(input_cb){", "},show:function(text,type,start,end){"),
           ("show:function(text,type,start,end){", "},hide:function(){if(!GodotDisplayVK.textinput")]
STDIN_A = 'result=window.prompt("Input: ")'
STDIN_B = "result=null"
GL_FREE_TABLES = ("buffers", "framebuffers", "renderbuffers", "vaos", "queries", "syncs", "textures")


def _glfree(t: str) -> tuple:
    a = "GL.%s[id]=null" % t
    b = "(GL.%s[id]&&(GL.%s.__syFree||(GL.%s.__syFree=[])).push(id)),GL.%s[id]=null" % (t, t, t, t)   # 只回收原来有对象的编号：重复删除 / 删 0 不会把同一个编号放进栈两次
    return a, b


def patch_index_js(path: str) -> None:
    with open(path, encoding="utf-8") as fh:
        s = fh.read()
    # Validate every anchor before writing, including when upgrading an older export.
    if s.count(ANCHOR) != 1 or (s.count(COPY) + s.count(SHARE)) != 1:
        raise SystemExit("index.js 音频补丁锚点不匹配（Godot 网页引擎变了？docs/50 §40）")
    s = s.replace(LEGACY_INJECT, "", 1)
    if INJECT not in s:
        if "window.__syAudioFree" in s:
            raise SystemExit("index.js 带有未知版本的音频补丁")
        s = s.replace(ANCHOR, ANCHOR + INJECT, 1)
    s = s.replace(COPY, SHARE, 1)
    pairs = [(FS_COPY, FS_OWN), (FETCH_A, FETCH_B), (GROW_A, GROW_B), (REG_A, REG_B), (CH_A, CH_B), (FSS_A, FSS_B), (DPR_A, DPR_B), (GLID_A, GLID_B), (DEPTH_A, DEPTH_B)]
    if GLN_B not in s and s.count(GLN_A) != 1:
        raise SystemExit("index.js GL 编号补丁锚点不匹配：counter:1（docs/332 §4）")
    pairs.append((GLN_A, GLN_B))
    pairs += [_glfree(t) for t in GL_FREE_TABLES]
    pairs += [(POSR_A, POSR_B), (LOOP_A, LOOP_B)]
    if POS_A in s:   # 改后的文字是改前的一部分，不能靠「b 已在」判断打没打过
        pairs.append((POS_A, POS_B))
    elif "connectPositionWorklet" not in s or "getPositionWorklet()" not in s:
        raise SystemExit("index.js 声音位置补丁锚点不匹配（docs/50 §54.34）")
    for a, b in pairs:
        if b in s and a != POS_A:
            continue
        if s.count(a) != 1:
            raise SystemExit("index.js 主包 / 堆增长补丁锚点不匹配：%s（docs/319 §10）" % a[:40])
        s = s.replace(a, b, 1)
    for a, z in TEXT_IN:
        i = s.find(a)
        j = s.find(z, i)
        if i < 0 or j < 0 or s.count(a) != 1:
            raise SystemExit("index.js 文字输入补丁锚点不匹配：%s（docs/99）" % a[:40])
        s = s[:i + len(a)] + s[j:]
    s = s.replace(STDIN_A, STDIN_B)
    hits = text_inputs(s)
    if hits:
        raise SystemExit("index.js 里还有能打字的地方：%s（docs/99）" % hits)
    with open(path, "w", encoding="utf-8", newline="\n") as fh:
        fh.write(s)


def text_inputs(s: str) -> list:
    """网页文本里能让玩家打字的地方（export_web.py 出包时也查一遍 index.html / index.js 和 GDScript 里的 JS）。"""
    return sorted(set(re.findall(r"""<input\b|<textarea\b|create(?:Element)?\(["'](?:input|textarea)["']|content[eE]ditable|\.prompt\(""", s)))
