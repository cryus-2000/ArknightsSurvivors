# 415 干员代码按编队加载（方案，11-25）

> 状态：方案，待协调人审。11-25 用户拍板「干员会加到约 28 人，早改早好」。接 docs/319 §15.4 / §16.4。
> 分支：`claude/amazing-swartz-3552cc`。合入等用户说「合」。

## 0. 结论先说

- 现在只上场 3 人也要编译全部干员代码：积木链 **1.10 MB** 源码（公用 ob_* 0.36 + 各人 seg_* 0.74）、fx_pxplane 的 12 个干员文件 0.35 MB（另 7 个已经是运行时读）、终结技各人招式约 0.45 MB。
- 拆完后常驻只剩公用部分 + 编队 3 人（约 3 × 60–90 KB），按 docs/319 §15.4 的比例估 **WASM 在用 −20 MB 上下**，人数到 28 也不再涨。实测数字在 §8 量完补上。
- 做法的核心只有一条：**每个 seg 文件从「继承上一个 seg」改成「继承公用链尾 ob_hw」**。这样 seg 里调公用函数照旧不加前缀，一行不用改；只有「公用 → seg」「seg → 别的 seg」「data_operator → seg」这三类跨文件调用改成经一个按需加载的入口。改法是脚本按「函数定义在哪个文件」机械替换，不手改逻辑。
- 行为、数值、画面不变；每步过 blocks_eq、theme_parity、--auto、同种子 1 局。

## 1. 现状（读代码核实）

| 部分 | 文件 | 源码 | 现在怎么编译 |
|---|---|---|---|
| 公用积木 | ob_geom → ob_core → ob_check → ob_fx → ob_vortex → ob_summon → ob_elite → ob_hw | 360 KB | 链头 |
| 各人积木 | seg_hoshiguma → seg_angelina → … → seg_skalter → seg_lappland → seg_gladiia → seg_ling（20 个） | 737 KB | 接在 ob_hw 后面，一条链 |
| 门面 | op_blocks.gd（extends seg_ling） | — | 链尾 |
| 数据干员 | data_operator.gd（extends character.gd） | 97 KB | `preload(seg_skalter)`，其余 19 个名字是它的别名 |
| 基类 | character.gd | 140 KB | `preload(seg_angelina)`（带出链的前 10 节） |
| 平面特效 | fx_pxplane.gd + 19 个 fx_pxplane_<人>.gd | 64 + 590 KB | 12 个 const preload，7 个已运行时 load |
| 终结技 | ult_moves.gd（公用 + 德克萨斯 / 能天使 / 乌尔比安 / 浊心斯卡蒂 / 凯尔希）、ult_moves_b（7 人）、ult_moves_c（8 人）+ ult_px_* 7 个 | 115 + 116 + 143 + 120 KB | ult.gd 全部 preload |

跨文件调用的现状（脚本统计，不含注释）：
- 链上靠前的文件调靠后文件的函数，一律经 `_F()`（运行时 `load(op_blocks.gd)` 再调静态函数），共约 260 处：ob_hw 140、ob_core 59、ob_check 25、ob_summon 12、ob_fx 8、几个 seg 二十来处。
- 靠后的文件调靠前的，**不加前缀**直接调（继承链可见）。
- data_operator 用 `ObCore.` / `SegTexas.` … 调，约 230 处；这些名字全是 SegSkalter 的别名，**别名名不一定等于函数真正所在的文件**，替换时按实际定义位置。
- 外部按路径运行时 load 某个 seg 再调：fx_pxplane / _ey / _gl / _lg / _mz / _sa / _sz / _ul、fx_recipe，共 10 处。
- 链上没有同名函数（已查），没有非静态函数；有 `static var` 的 seg：angelina、exusiai、saria、ulpianus（缓存 / 计时用）。

## 2. 拆完的结构

### 2.1 公用基类留什么

- **ob_geom → … → ob_hw 原样不动**，仍是一条链、启动页预编译。它们是所有干员共用的积木执行器、校验器、召唤 / 精英化 / 手写迁移的框架。
- 判断「是不是公用」只看一条：**不靠 seg 也能编译**。ob_* 本来就满足（它们调 seg 都走 `_F()`）。
- 新增一个小入口（放 ob_core，替掉 `_F()`）：
  ```gdscript
  static var _segs := {}                     # 段名 → 已加载的脚本
  static func _S(name: StringName):          # 用到才 load；同一段只 load 一次
      var s = _segs.get(name)
      if s == null:
          s = load("res://scripts/characters/blocks/%s.gd" % name)
          _segs[name] = s
      return s
  static func seg_release(keep: Dictionary) -> void   # 跨局：只留 keep 里的段
  ```
- seg 里的 4 处 `static var` 挪进 ob_core 的一个公用字典（按段名分键），否则 Godot 4.4 会把带静态变量的脚本永久留在 GDScriptCache（`static_gdscript_cache`），卸不掉。行为不变（都是缓存 / 计时）。

### 2.2 每名干员一个独立的类

- `seg_<人>.gd` 第一行改成 `extends "res://scripts/characters/blocks/ob_hw.gd"`。编译一个 seg 只编它自己（ob_hw 链已编好、共用），调公用函数照旧不加前缀。
- 文件名、函数名、函数体都不改，只改跨段调用（§2.3）。所以 diff 基本是一行一行的前缀替换，便于审。
- **seg_ling 照旧**：按任务要求暂不动它的加载方式（HIDDEN 6 人导出排除是 refactor-theme-1 的单子）。它也改继承 ob_hw（不然它继承的 seg_gladiia 会把半条链拖回来），但由门面开局常驻 load，不走按编队，等那边定了再并入。
- 平面特效：fx_pxplane.gd 剩下 12 个 const preload 改成和另外 7 个一样的运行时 load（已有现成写法 `_exm` / `_anm`…），按干员 id 取。
- 终结技：ult_moves_b / c 和 ult_moves.gd 里各人的段，按「公用 / 每人」拆成 `run/ult_op/<id>.gd`（每人一个，接口沿用现有 `handles / aim_kind / aim_r / start / step`），三个文件里「公用」节合进 `ult_moves_common.gd`；ult_px_*（各一人专用）跟着各人的文件 load。ult.gd 里那 7 个 ult_px_* 的 preload 也改运行时取。ult_pixfx / ult_fx_c 是多人共用，留常驻。

### 2.2a 第 3 步实测后的调整：4 个段改为常驻公用（11-26）

`--seglog` 全员单人局（tools/seg_manifest.py）显示：德克萨斯段（冲刺 / 回马剑 / trig.on_leader_dash / dash_mod，每帧 `tx_update` / `tx_sustain` 给**所有**干员写状态）、能天使段（弹体与次数型技能：`attack.shape = projectile` 就要用）、安洁莉娜段（悬浮 / 重力弹 `airborne_tick`）、星熊段（`shape.line` / `verb.field` 的落点）其实是全员共用的框架。
硬拆要把几十个函数挪走并改执行顺序，收益只有 158 KB，所以这 4 段**常驻**：data_operator.gd 直接 preload（`_SEG_ALWAYS`），启动页随公用一起编。
其余 15 段（另加令段常驻不变）按编队读。

公用代码里「每名干员都走到」的调用按两种方式处理，都不改执行到的逻辑：
- **挪进 ob_hw**（tools/seg_move.py，函数体原样剪过去）：`e5_scan`、`hw_active_left`、`hw_status_items`、`hw_draw_rings`、`hw_native_signals`、`hw4_busy`、`hw_draw_look` / `_hw_ring_one` / `hw_draw_outline`、`hw_parse_cond`、`hw_status`、`hw_fx_is`、`hw_atk`（谁都会走到的通用小函数）；
- **调用处先判断**：条件照抄被调函数开头的「不是我就返回」（如 `hw.has("sg")`、`id == "skalter"`、`pools` 非空），判断不成立就不进那个段。

全员清单结果（game/data/op_segs.json）：每人 0–5 段，常见是「自己的段 + 艾雅法拉段」。艾雅法拉段被 9 人带进来，因为 `verb.affect` / `st.fragile` / `st.burn` 这几个通用状态积木的状态与计时（`_hw2` / `_hw2_tick`，174 行，和她的弹体 / 熔岩混在一起）在她的段里；拆开要动执行顺序，列为后续可选项（§7.4）。

### 2.3 积木间互相调用怎么改

全部由脚本 `tools/seg_split.py` 机械替换，规则只有三条（依据：每个名字实际定义在哪个文件）：

| 原写法 | 定义在 | 改成 |
|---|---|---|
| `_F().foo(...)` | 公用 ob_* | `foo(...)`（seg 里）/ 保留类名（ob 里本来就能直接调） |
| `_F().foo(...)` | seg_x | `_S(&"seg_x").foo(...)` |
| seg_y 里不加前缀的 `foo(...)` / 常量 `FOO` | 另一个 seg_x | `_S(&"seg_x").foo(...)` / `_S(&"seg_x").FOO` |
| data_operator 里 `SegTexas.foo` / `ObCore.foo` | seg_x / 公用 | `ObCore._S(&"seg_x").foo` / 公用照旧（别名改指 ob_hw） |
| 外部 `load(".../seg_x.gd").foo` | 若 foo 实际在别的段 / 公用 | 改到真正的文件 |

替换后 Godot 编译期就会抓出所有漏网的跨段不加前缀调用（不再继承就找不到名字），不会静默出错；只有外部那 10 处运行时 load 是动态调用，逐条人工核对。

### 2.4 关键难点：公用里「每帧无条件」调到 seg

例：ob_hw 的绘制每帧都 `_F().hw_draw_waves(o)`，函数一进去看 `o.hw` 没有浪墙就返回。按需加载后，这种调用会让**每个干员都把那个 seg load 进来**，等于白拆。

处理：把函数入口的「我不管这个干员」判断提到调用处（同一个条件，原样搬），条件不成立就不进 seg。不改任何会执行到的逻辑。

找全它们的办法（不靠读代码猜）：调试版 `_S` 第一次 load 一个段时打印 `SEGLOAD <段> by <干员>` 和调用栈；20 人各单人跑一局 --auto，凡是「段不属于本人」的加载就是要提的条件。最后固化成快检项 `seg_lazy`：单人局只许出现本人用到的段（清单 = `data/op_segs.json`，脚本从单人局生成并入库，新干员同样生成）。

### 2.5 加载、卸载的时机

| 时机 | 做什么 |
|---|---|
| 启动页 | 照旧预编译公用（data_operator + ob 链 + character），不再带出 seg |
| 开局（载入页） | `seg_release({})` 清掉上一局 / 图鉴留下的段，再按编队 3 人的 `op_segs.json` 预 load 全部要用的段（seg + fx_pxplane_<人> + ult_op/<id>）。避免局内第一次出招时才编译卡一下 |
| 入队 | 招募卡选定那一刻（局内暂停中）预 load 新人的段；漏的也会在第一次调用时按需 load，不会出错，只是可能卡一帧 |
| 离队 | **不卸**。离队后其召唤物 / 场上特效 / 延迟队列可能还在跑；WASM 只涨不缩，中途卸也降不了容量 |
| 跨局 | 下一局开局时统一 `seg_release`。手机网页本来就整页重载（docs/319 §14），这一步主要给电脑网页 / 桌面 |
| 图鉴演示 | 演示到谁就按需 load 谁；回标题 / 开局时一并释放 |

### 2.6 和启动页预编译 `web/boot_op_script` 的关系

- 开关保留、含义不变：启动页先编译「干员公用脚本」（现在是全部干员）。拆完后这一项编的量变小（约 0.46 MB 而不是 1.56 MB），编译时的临时内存也跟着小。
- `boot_operator_order.json`（网页启动页按顺序读的干员文件清单）去掉 seg / 各人特效文件，改成载入页按编队读。
- `--bal=web/boot_op_script=0` 退回的旧路径照旧可用（只是编译点挪到载入页）。

## 3. 新干员以后怎么接

1. 新段 `seg_<人>.gd` 写 `extends ".../ob_hw.gd"`，调公用函数不加前缀；调别人的段用 `_S(&"seg_x").foo`（尽量别调，公用的东西往 ob_* 挪）。
2. 公用代码要调新段 → 写 `_S(&"seg_<人>").foo(o)`，且**调用处先判断是不是这个人的积木**（§2.4）。
3. 终结技写 `run/ult_op/<id>.gd`（`extends` ult_moves_c.gd，分派里 `_OP("<id>")._xx_start / _xx_step`，`ult_ops.gd IDS` 登记；只她用的 `ult_px_*` 由这个文件 preload，ult.gd / ult_draw 经 `UltOps.px(id)` 且先判断 `g.has_meta("ult_px_…")`）；平面特效写 `fx_pxplane_<缩写>.gd` 并在 fx_pxplane 的 `PX_OF` 登记。
4. 跑 `python tools/seg_manifest.py --write` 重生成 `data/op_segs.json`（全员各跑一局单人短局，约 30 分钟；打印每个「读到别人的段」的调用处），快检 `seg_lazy` 会抓「别人的局 load 了你的段」。`python tools/gen_boot_order.py --operators` 重生成启动页干员预读表。
5. new-operator 技能清单（.claude/skills/new-operator/SKILL.md ③ / ④ / 终结技一条）已加（第 6 步）。

## 4. 分几步提交（每步都过 blocks_eq / theme_parity / --auto / 同种子 1 局）

| 步 | 内容 | 风险 |
|---|---|---|
| 0 | 改前量：网页 `perf_web.py --memlive` 两组编队 + 启动编译耗时（§8），记进本文 | 无 |
| 1 | `_S` 入口 + 静态变量挪进公用；`_F()` 暂时仍指门面。纯加法 | 低 |
| 2 | `seg_split.py` 一次性改：各 seg 继承 ob_hw、跨段调用全部改 `_S`、data_operator / character / operator_validate 的 preload 改指 ob_hw、门面 op_blocks.gd 删（或留空壳给测试）。此步之后链已经断开，但开局仍 load 全部段（行为最保守） | 中：机械替换面大，靠编译 + blocks_eq 兜底 |
| 3 | §2.4 提条件 + `SEGLOAD` 调试输出 + `op_segs.json` + 快检 `seg_lazy`；开局 / 入队按编队预 load，`seg_release` | 中 |
| 4 | fx_pxplane 剩余 12 个改运行时 load | 低 |
| 5 | 终结技拆 `ult_op/<id>.gd` + `ult_moves_common.gd`，ult.gd 的 ult_px_* 改运行时取 | 中：文件大，但接口已经是按 id 分派 |
| 6 | 启动页 / boot_operator_order 调整；改后量（§8）；本文补数字；new-operator 技能加 §3 | 低 |

每步一个提交；第 2 步单独一个提交只含机械替换，方便协调人对着脚本审。

## 5. 测试口径

- blocks_eq（手写与积木同 seed 逐字节）：每步。
- theme_parity 零差异：每步。
- --auto 快检：本机只跑相关项；全量走云端（docs/41 现行做法）。
- 同种子对照：每步 1 局（改的是局内代码加载结构）。
- 新快检 `seg_lazy`（第 3 步起）：20 人各单人短局，只许 load 清单内的段；外加一局 3 人编队 + 中途入队。

## 6. 不在本单内

- HIDDEN 6 人的导出排除（refactor-theme-1）；seg_ling 的按编队加载等那边合入后补一步。
- character.gd（140 KB）本身里的各人代码：先不动，量完看占比再说。
- 贴图 / 音频：早已按需，不动。

## 7. 待协调人定

1. 第 2 步删掉 op_blocks.gd 门面（测试脚本若引用就改指 ob_hw），还是留一个空壳？建议删，免得以后又有人 preload 它把全部段带回来。
2. 「离队不卸、跨局统一卸」是否同意。
3. 终结技拆分（第 5 步）量最大、收益约 0.45 MB 源码，可以排在积木之后单独评审。

（11-25 协调人：三条都按建议；另加入队预读不落战斗帧、热路径别每帧查字典、§8 填完再进下一步。）

4. 后续可选：把艾雅法拉段里通用状态积木（affect / fragile / burn 的状态与计时）拆进公用，9 名干员可少读一个 56 KB 的段。要改 `_hw2_tick` 的分段，单独一步、单独审。

## 8. 实测（第 0 步 / 第 6 步填）

量法：`perf_web.py run --mobile --dpr 3 -- --memlog --memlive --ftrec --quality=mid --ftdo=title:3:go --realtime --maxt=45 --seed=13`，测量包 = main 代码（99c5089bc）。
A = 艾丽妮 + 乌尔比安 / 归溟幽灵鲨，B = 维什戴尔 + 安洁莉娜 / 德克萨斯。启动编译耗时 = 启动页逐个读干员相关脚本（积木 / data_operator / character / fx_pxplane / ult）的 `PF FTLOAD` 之和（只记 >40 ms 的，单个 seg 200–420 ms）。

| | 改前 A | 改前 B | 第 3 步后 A | 第 3 步后 B |
|---|---|---|---|---|
| 启动页编译干员脚本耗时 | 4.37 s | 3.62 s | **0.66 s** | **0.72 s** |
| WASM 在用：启动页开始 → data_operator 编完 | 104 → 135 | 104 → 135 | 101 → **111** | 101 → **111** |
| WASM 在用：标题页 / 局内 | 243 / 245–247 | 243 / 245–247 | **239 / 241–243** | **238 / 241–242** |
| WASM 容量（标题页起一直不变） | 286 | 286 | 286 | 286 |
| 3 人编队载入页额外读段 | — | — | 6 段，每段 9–57 ms | 0 段（3 人都只用常驻段） |

第 3 步后（测量包 a03a9bbd5）：
- **启动编译快了约 3 秒**：启动页不再编 15 个各人的段。
- **WASM 在用只少 4–5 MB**，容量仍停在 286（离 238 档还差 1–5 MB）。data_operator 编完那一刻少了 24 MB，但标题页只差 4–5 MB：一是 A 组（艾丽妮编队）载入页还要读 6 个段；二是 memlive 量的是「容量减去放得下的 1 MB 块」，编译临时内存留下的碎片也算在用，单个时刻的差值不稳。按源码量估：第 3 步只少编约 0.4 MB 源码（4 段常驻 158 KB + 艾丽妮 / 艾雅法拉 / 逻各斯段常被带进来），按 §15.4 的比例（1.84 MB 源码 ≈ 25 MB）正好约 5 MB。fx_pxplane（第 4 步，12 个文件 0.35 MB）和终结技（第 5 步，约 0.45 MB）做完再看能不能压到 238 档以下。
- **中途入队**：手机仿真里机器人选逻各斯，`squad.add` 那一下同步新读 3 段 **115 ms**（`PF SEGWARM`）。已改（8fa7db425）：招募卡出现时（面板期间暂停）每帧预读一个候选人的段，最长一帧 57 ms（仿真），确认那一帧只补没来得及读的；面板一关就停、放掉没选中的人。机器人局在同一帧选卡，量不到这条路径；玩家局面板至少开 1 秒以上，5 段以内都能在面板期间读完。
- **电脑网页帧时**（`--desk 1920x1080 --dpr 1`，艾丽妮 + 乌尔比安 / 归溟幽灵鲨，9–10 分 `m09` 与最终 Boss `m10F`，改前 / 改后交替各 2 轮，单位 ms）：

| 轮 | 包 | m09 中位 / P95 / P99 | m10F 中位 / P95 / P99 |
|---|---|---|---|
| 1 | 改前 99c5089bc | 54.5 / 139.2 / 196.8 | 37.3 / 71.7 / 102.6 |
| 2 | 第 3 步 a03a9bbd5 | 49.0 / 79.9 / 94.6 | 31.9 / 57.5 / 85.1 |
| 3 | 改前 | 56.4 / 112.2 / 150.9 | 58.4 / 89.9 / 174.0 |
| 4 | 第 3 步 | 33.6 / 53.5 / 64.9 | 29.8 / 54.3 / 75.5 |

  两轮新版都不慢于旧版，**没有变差**（`_S` 查表、调用处判断没有带来可见开销）。本机负载波动大，新版看起来更快的部分不据此下结论。

注：容量按 1.2 倍一档跳（138 → 165 → 198 → 238 → 286）。改前标题页在用 243，比 238 档高 5 MB，所以停在 286；在用降到 238 以下就有机会少一档。

### 8.2 网页缺省不在启动页预编译干员脚本（03193f810，协调人 11-26 同意 `web/boot_op_script` 网页缺省 0）

同编队（艾丽妮 + 乌尔比安 / 归溟幽灵鲨）、同参数（`--memlog --memlive --ftrec --quality=mid --ftdo=title:3:go --realtime --maxt=45 --seed=13`，不加 --bal，走各包缺省），改前 99c5089bc / 改后 03193f810 各一局。
载入页总耗时 = `FTMARK loading → game`；载入页长帧 = `FTLONG seg=loading`；首帧 = `FTLONG seg=game` 开头那几帧。

| | 手机仿真 改前 | 手机仿真 改后 | 电脑网页 改前 | 电脑网页 改后 |
|---|---|---|---|---|
| 启动 → 标题可点 | 7.34 s | **3.76 s** | 12.81 s | **7.10 s** |
| 进局载入页总耗时 | 10.26 s | **9.88 s** | 38.19 s | **30.74 s** |
| 载入页长帧（个数 / 最长 / 合计） | 17 / 2235 / 8485 ms | 10 / 2133 / 8297 ms | 23 / 7392 / 27494 ms | 24 / 5322 / 20599 ms |
| 进局首帧（及第二个长帧） | 1689 ms（+2297 ms @2.3 s） | **1118 ms**（+1963 ms @2.0 s） | 7926 ms | 7674 ms |
| 局内 WASM 在用 / 容量 | 246 / 286 | **219 / 238** | 283 / 343 | **255 / 286** |

- 干员脚本不在启动页编以后，**载入页没有变长**：编队用到的段只占几帧（每帧一段），载入页本来就在等贴图 / game.gd 编译；两边载入页总耗时、长帧都持平或略少。
- **首帧没有新增卡顿**：进局首帧那一下（建局）两边都有，改后不比改前长（手机 1.7 → 1.1 s）。
- **WASM 容量少一档**：手机 286 → 238、电脑 343 → 286（局内在用少 27–28 MB）。
- 电脑网页这一组跑的时候本机同时在跑快检（2 个 Godot），绝对值偏大、波动大，只看同条件下的新旧对比。

### 8.3 第 5 步：终结技按编队读（8f1f5feec / aed0f0471）

- ult_moves_b / c 里 15 人的招式拆到 `run/ult_op/<id>.gd`（公用留 6 + 10 KB），7 个各一人专用的 `ult_px_*` / `an_fine` / `wd_proto` 跟着各人文件读；ult.gd / ult_draw / ult_fx_c 只在她的状态（meta）在场时取。
- 验证：blocks_eq 28 局逐字相同（对改前日志）、theme_parity 7/7、ult_playback / ult_aim / seg_lazy / 全员冒烟通过；带窗口 ult_bench（转平面全开）艾丽妮 / 斯卡蒂 / 水月 / 歌蕾蒂娅 / 星熊 / 安洁莉娜 / 维什戴尔各 4 次 0 报错；--auto 只有 main 上原有的 5 项红。
- 手机仿真（同 §8 量法，A / B 两组，测量包 aed0f0471 对 03193f810）：启动页 gallery 那一刻在用 132 → **120**（容量 165 → 138 推迟一档），标题页建好 213 → **210**，局内 219–220 不变（编队里的人照样要读），**容量仍 238**。
- 汇总（手机仿真、艾丽妮编队，改前 99c5089bc → 现在）：启动页编干员脚本 4.37 → 0 s（网页不再预编译），启动 → 标题 7.3 → 3.8 s，载入页 10.3 → 9.9 s，局内 WASM 在用 245–247 → **219–220**、容量 **286 → 238**。

### 8.4 合 main e1c85b5a9 后 + 第 5 步补（392deda94，协调人 12-02）

- 合入 main e1c85b5a9（冲突：seg_angelina `_heavy` 保留 `_SV.D` 并加 main 的 `e.heavy`；新干员技能说明两边合并）。萨米新干员（提丰 / 圣聆初雪）main 上还没有，没有可改的；以后按 new-operator 技能直接写成 seg + ult_op。
- 第 5 步补：ult_moves.gd 自己的 5 人（德克萨斯 / 能天使 / 斯卡蒂·浊心 / 凯尔希 / 乌尔比安）拆进 ult_op（`tools/ult_split.py --base=ult_moves`），能天使的 `ult_px_exusiai` 跟着她读；ult_fx_c.gd 只被流明 / 水月 / 归溟幽灵鲨 / 铃兰用的函数挪进各自 ult_op（`tools/ult_fx_split.py`），ult_fx_c 剩 1.9 KB 公用。现在 ult_moves / _b / _c 只剩公用部分，20 人招式全部按编队读。
- 验证：blocks_eq 14 局与**本机跑的 main e1c85b5a9** 逐字相同。对 git 金样有 2 局（lumen seed1、eqtest seed1）差在 `h=`（敌人总血）末位 0.001；main 自己的代码在本机跑也是同样的差，是云端录金样与本机浮点末位不同，与本分支无关。theme_parity 9/9（含萨米 sami_p0 / sami_short）；ult_playback / ult_aim / seg_lazy / smoke 通过；--auto 221 项全过；带窗口 ult_bench（转平面全开）20 人各 4 次 0 报错。
- 手机仿真（§8 量法，艾丽妮 + 乌尔比安 / 归溟幽灵鲨，各一局；萨米局用 `--theme=sami`，已核对读的是萨米素材）：

| | 水月 main e1c85b5a9 | 水月 392deda94 | 萨米 main | 萨米 392deda94 |
|---|---|---|---|---|
| 启动 → 标题可点 | 7.10 s | **3.09 s** | 7.64 s | **3.52 s** |
| 启动页 gallery 那一刻 在用 / 容量 | 157 / 198 | **112 / 138** | 158 / 198 | **112 / 138** |
| 标题页 WASM 在用 | 250 | **217** | 251 | **217** |
| 局内 WASM 在用（最高） / 容量 | 250 / 286 | **222 / 238** | 251 / 286 | **222 / 238** |
| 进局首帧 | 2060 ms | **1331 ms** | 2172 ms | **1379 ms** |

  main 上还没有 docs/415 任何一步（含网页不预编译），所以这一列是整个 docs/415 的合计效果：在用少 28–29 MB，容量少一档（286 → 238），启动到标题快约 4 秒。萨米与水月数字基本相同（编队一样，主题差的是贴图不是脚本）。
