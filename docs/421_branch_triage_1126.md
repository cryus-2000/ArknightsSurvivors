# 421 · 分支清理与磁盘清单（11-26，整理会话）

> 起因：用户 11-26「分支太多导致合并回退」（萨米敌人贴图被整份退回水月占位）、磁盘紧张。
> 本文只读分析：**没合 main、没推送、没删分支、没删文件**。每一项删除都等协调人 / 用户点头。
> 口径：main = `91d412b63`；`git branch --no-merged main` 共 320 条（不含本会话分支 319 条）。「cherry +」= `git cherry main <分支>` 里 main 没有等价补丁的提交数。

## 0. 结论

| 类 | 条数 | 处理建议 |
|---|---|---|
| a. 改动已全部在 main（cherry + = 0） | 41 | 直接 `git branch -D`；其中有工作树的先删工作树 |
| b. 11-20 前的实验 / 弃用（cherry + > 0） | 244 | 打 `archive/<分支名>` 标签后删分支（标签留住提交，不占额外空间；以后要找 `git tag -l 'archive/*'`） |
| c. 萨米在途（含被包含的子分支） | 31 | 按 §2 顺序合；子分支随包含它的分支进来，合完再删 |
| d. 拿不准 | 4 | 见 §4 |

- b 类里约 120 条是 11-01 至 11-19 的，协调人可扫一眼 §3 表里 11-15 之后的几十条再批量打标签。
- **删分支本身不省盘**：对象都在 23 GB 的主包里，要等重新打包（§6.3）才真正释放。删分支的收益是「看得清、合不错」。

## 1. 为什么会合错（11-25 萨米贴图回退）

- `claude/sami-night-integ`（= sami-enemy-data + sami-own-tables）里 `themes/sami/data/enemies.json` 的 `tex` 还是水月占位（`e_bone / e_fractal / e_floater …`）；`claude/sami-enemy-sprites` 与 `claude/sami-enemy-fx` 是萨米贴图（`e_sami_husk / e_sami_drone …`）。
- 两边都从同一条萨米主干长出，三方合并本来不冲突（模拟按 §2 顺序合，结果 `tex` 与 sami-enemy-fx 一致）；回退来自某次冲突时**整份取一边**。
- 规矩（已写进 spec/process §2）：冲突按下面「冲突点」逐处取，合完 `git show HEAD:game/themes/sami/data/enemies.json | grep '"tex"'` 核一遍。

## 2. 萨米在途：合入顺序与冲突点

萨米主干：`110f1f9ae`（已在 main）→ 25 个提交（`e0c7abe36`，enemy-sprites 由此分出）→ 39（`5e0c110c6`）→ 40（`6f0b3c0fd`）→ 各分支。包含关系：
`sami-terms ⊂ sami-loading-bg ⊂ sami-title-bg ⊂ sami-difficulty-bg`；`sami-terms ⊂ sami-ui-impl`；`sami-enemy-data、sami-own-tables ⊂ sami-night-integ`；`sami-enemy-fx、sami-sand-arena、sami-map-art-b5888f、sami-map-art-wip ⊂ tmp/sami-fx-rec7`（rec7 的补丁全在 rec8）；`upbeat-montalcini-b732a9 ⊂ sami-night-integ`；`sami-map-art-* ⊂ sami-snow-atmos`；`op-typhon ⊂ typhon-fx-redo`；`op-sbell2 ⊂ sbell2-fx`；`kind-dijkstra-f3682b ⊂ sami-enemy-sprites`。

按下表顺序用 `git merge-tree --write-tree` 逐个模拟（只建临时对象，不动分支）：

| # | 分支 | 领先 | 模拟结果 | 冲突点与取法 |
|---|---|---|---|---|
| 1 | `claude/hidden-ops` | 2 | 干净 | — |
| 2 | `claude/auto-red-fix` | 2 | 干净 | — |
| 3 | `claude/theme-toggle` | 16 | 1 处 | `tools/check.py`：两边加的检查项都留 |
| 4 | `claude/sami-boss-design-499a9f` | 25 | 干净 | 纯文档（359 §2.6、393） |
| 5 | `claude/sami-night-integ` | 75 | 4 处 | `00_index` 两边行都留；`balance.json` 按键合（萨米键取本分支）；`run/boss_bench.gd` 两边功能都留；`themes/sami/theme.json`：**name 取 theme-toggle**，ui 段两边键都留 |
| 6 | `claude/sami-midboss-v2` | 40 | 4 处 | `docs/392`、`balance.json`、`boss_bench.gd / tools/boss_bench.py`：中期 Boss 数值取本分支（用户 11-26 后最新），测试台两边列都留 |
| 7 | `claude/sami-canon-names` | 44 | 干净 | — |
| 8 | `claude/sami-term-clean` | 47 | 1 处 | `theme.json`：同 #5 |
| 9 | `claude/sami-difficulty-bg` | 57 | 3 处 | `theme.json` 同 #5；`tools/web/loader.js`、`tools/export_web.py`：**以 theme-toggle 为准**，再并入 sami-title-bg 的 `THEME==='sami'` 判断 |
| 10 | `claude/sami-ui-impl` | 45 | 干净 | — |
| 11 | `claude/sami-enemy-sprites` | 39 | 干净 | 合完核 `enemies.json` 的 `tex` |
| 12 | `tmp/sami-fx-rec8`（rec7 的新版，fx-declutter 会话在做；模拟用的是 rec7） | 130 | 6 处 | `enemies.json` **tex 以 sami-enemy-fx 为准**；`sami_boss.gd`、`balance.json`、`docs/392`、`boss_bench.*`：Boss 招式与数值取 #6 midboss-v2 的版本，特效字段取本分支；`00_index` 两边行都留。建议先让 fx-declutter 会话把 rec8 rebase 到 #11 之后再合 |
| 13 | `claude/sami-snow-atmos` | 12 | 干净 | — |
| 14 | `claude/sami-kingdom-fx` | 24 | 干净 | — |
| 15 | `claude/typhon-fx-redo-aff7cf` | 37 | 1 处 | `tools/prts_spine.py` 两边改动都留 |
| 16 | `claude/sbell2-fx-334712` | 30 | 9 处 | 与 #15 同改 `op_blocks / data_operator / seg_hoshiguma / fx_pxplane / ult*.gd / ult_text.json`：**让 sbell2 会话 rebase 到 #15 之后**再合，别在合入时手解 |
| 17 | `claude/amazing-swartz-3552cc` | 14 | 5 处 | 干员代码拆分（重构）放最后，rebase 到全部萨米合入之后再合，冲突在 `seg_angelina / data_operator / op_blocks / fx_pxplane / ult_draw` |

- 表里冲突数是「前面都按合并结果继续往下」时的数，前一步若解得不同，后面会有出入。
- 用户还没说「合」的（提丰 / 圣聆初雪特效等，见记忆 fx-no-pop-no-copy）照旧等用户。
- 合完 1–17 后，c 类 31 条分支全部可删（子分支已被包含）。

## 3. 逐条清单

### 3a. 改动已全部在 main（41 条，可直接删）

| 分支 | 最后提交 | 领先 main | cherry + | 改动文件 | 最后一条提交 | 备注 |
|---|---|---|---|---|---|---|
| `claude/vibrant-sinoussi-e0174e` | 2026-09-26 | 1 | 0 | 2 | 同 seed 复现：伤害数字抖动改用 vrng（飘字条数取决� |  |
| `gameplay/b1b2` | 2026-09-26 | 1 | 0 | 3 | 玩法 B1/B2：事件选项不再吞掉待处理的升级；藏品集� |  |
| `tools/final-boss-split` | 2026-09-26 | 1 | 0 | 2 | balance_run：最终 Boss 按类型分行（机器人 × 类型：出� |  |
| `boss/b0` | 2026-09-27 | 2 | 0 | 6 | Boss 在场刷怪倍率拆成 spawn_boss_mult_mid / _final（缺省读 |  |
| `tools/ab-difficulty` | 2026-09-27 | 5 | 0 | 6 | 普通机器人回圈 v2：溟痕绕行挪到回圈之后（v1 把溟� |  |
| `credits-ofl` | 2026-10-01 | 1 | 0 | 2 | 致谢加字体一条（Noto Sans CJK SC / Noto Sans SC / Noto Serif S |  |
| `itch-cover` | 2026-10-01 | 1 | 0 | 5 | itch 封面重做三变体（备选，待用户选）：tools/promo_co |  |
| `itch-cover-de` | 2026-10-01 | 1 | 0 | 4 | itch 封面半身特写版 D / E（仿《黎明前 20 分钟》封面� |  |
| `touch-menus` | 2026-10-01 | 1 | 0 | 6 | WIP 触屏菜单点击区与小字（待快检） |  |
| `touch-menus2` | 2026-10-01 | 1 | 0 | 6 | 触屏菜单按钮点击区与小字：引导上一页 / 下一页 / � |  |
| `touch-ui` | 2026-10-01 | 1 | 0 | 16 | 触屏验收修复（itch 移动端，16:9 / 19.5:9 / 20:9）：提示 |  |
| `copy-fix2` | 2026-10-12 | 1 | 0 | 7 | Merge remote-tracking branch 'origin/main' into copy-fix2 |  |
| `ui-settings-esc` | 2026-10-14 | 1 | 0 | 11 | 设置页改 70% 面板 + 右上角 ×、各层 Esc 与输入法按键 |  |
| `ui-settings-esc2` | 2026-10-14 | 1 | 0 | 11 | 设置页改 70% 面板 + 右上角 ×、各层 Esc 与输入法按键 |  |
| `elite-dark` | 2026-10-15 | 1 | 0 | 2 | 精英冷色描边旋钮 render/elite_rim（缺省 0 = 关，待定档 |  |
| `hd-ui-audit` | 2026-10-15 | 2 | 0 | 4 | Merge branch 'main' into hd-ui-audit |  |
| `hudb-cleanup` | 2026-10-15 | 1 | 0 | 5 | 删 HUD 合批 OPT_HUDB 已定案的旧实现（docs/101 S2 界面侧� |  |
| `rename-plan` | 2026-10-15 | 1 | 0 | 2 | 改名预案：docs/101 界面影响清单（窗口 / 网页标题、W |  |
| `claude/op-standardize` | 2026-10-20 | 2 | 0 | 3 | docs/108 §12：截图对照口径（像素不确定，改用逐帧 ev |  |
| `claude/base-trim` | 2026-10-21 | 4 | 0 | 15 | docs/111 §6 base-trim：入队回复 0.9→0.6 无成长 标准 63.7� |  |
| `claude/gladiia-drag-stun` | 2026-10-21 | 3 | 0 | 5 | 歌蕾蒂娅第 8 轮：hookshot 新参数 push_out（线上比落点� |  |
| `claude/meta-rebase` | 2026-10-22 | 1 | 0 | 3 | 局外树改版候选 1（docs/109 §14 v4）：基础砍（队长最� |  |
| `claude/meta-generous` | 2026-10-24 | 1 | 0 | 9 | Merge remote-tracking branch 'origin/main' into claude/meta-generous |  |
| `claude/izumik-tune-diff1031` | 2026-10-31 | 2 | 0 | 432 | Merge branch 'claude/izumik-tune' into claude/izumik-tune-diff1031 |  |
| `claude/late-audit-1102` | 2026-11-02 | 1 | 0 | 2 | docs/221：后期实战画面巡检（11-02）——清单 11 条 + � |  |
| `codex/clarity-validation-carrier` | 2026-11-04 | 1 | 0 | 26 | Verification carrier only: three independent clarity candidates; not a |  |
| `codex/clarity-validation-carrier-r3` | 2026-11-04 | 1 | 0 | 0 | Verification carrier only: revision 3 clarity candidates, not integrat |  |
| `codex/clarity-validation-final` | 2026-11-04 | 1 | 0 | 21 | Local transport carrier for clarity final cloud validation; not produc |  |
| `claude/english-plan` | 2026-11-05 | 4 | 0 | 13 | 【本地化】英文超框预检：tools/l10n/overflow_check.py 用� |  |
| `fxaudit/angelina-before` | 2026-11-05 | 1 | 0 | 28 | Merge commit '2b9423acb' into fxaudit/angelina-before |  |
| `ultinv/kaltsit` | 2026-11-05 | 1 | 0 | 1 | ult inventory tool on kaltsit |  |
| `ultinv/lappland` | 2026-11-05 | 1 | 0 | 1 | ult inventory tool on lappland |  |
| `ultinv/skalter` | 2026-11-05 | 1 | 0 | 1 | ult inventory tool on skalter |  |
| `ultinv/specter_unchained` | 2026-11-05 | 1 | 0 | 1 | ult inventory tool on specter_unchained |  |
| `claude/feedback-entry` | 2026-11-07 | 2 | 0 | 2 | 设置 v2：按钮文字变量显式 String（Variant 推断告警当� |  |
| `claude/ui-review-1107` | 2026-11-07 | 1 | 0 | 45 | Merge remote-tracking branch 'origin/main' into claude/ui-review-1107 |  |
| `codex/midboss-atlas` | 2026-11-10 | 1 | 0 | 5 | 手机释放已退场中期 Boss 的闲置弹幕图集 | （工作树 codex-midboss-atlas） |
| `codex/mobile-texture-residency` | 2026-11-10 | 1 | 0 | 6 | Pack Web battle effect strips without rescaling frames and retire unus |  |
| `codex/mobile-type-settlement` | 2026-11-10 | 3 | 0 | 8 | 手机2倍默认提亮小字，额外字形图集改为主动对照 | （工作树 codex-mobile-type-settlement） |
| `codex/web-audio-freed-decode` | 2026-11-10 | 1 | 0 | 2 | Release unused web music when its pending decode finishes |  |
| `codex/web-resident-memory` | 2026-11-10 | 2 | 0 | 5 | Install the master limiter only with a valid audio mix rate |  |

### 3b. 11-20 前的实验 / 弃用（244 条，打 `archive/<名>` 标签后删；按日期排）

| 分支 | 最后提交 | 领先 main | cherry + | 改动文件 | 最后一条提交 | 备注 |
|---|---|---|---|---|---|---|
| `art/promo` |  | 4 | 4 | 0 |  |  |
| `cachesync` | 2026-09-26 | 1 | 1 | 4 | A/B 基准跨云端机器共享（docs/44 ③）：缓存 key 加平� |  |
| `numbers-probe` | 2026-09-26 | 2 | 2 | 3 | 测试探针（仅测试分支）：--bal=段/键=值 覆盖 balance.j |  |
| `antispike` | 2026-09-27 | 3 | 1 | 2 | 测试探针（仅测试分支）：--bal=段/键=值 覆盖 balance.j |  |
| `b1-cal` | 2026-09-27 | 2 | 2 | 2 | 测试探针（仅测试分支）：--norelics / --relicmax=N |  |
| `close1` | 2026-09-27 | 12 | 6 | 8 | 收口轮 1 测试分支（先云端再合）：防暴毙 编队生命 |  |
| `early-hp` | 2026-09-27 | 1 | 1 | 1 | 测试探针（仅测试分支）：--bal=段/键=值 覆盖 balance.j |  |
| `early-hp2` | 2026-09-27 | 1 | 1 | 1 | 测试探针（仅测试分支）：--bal=段/键=值 覆盖 balance.j |  |
| `early-hp3` | 2026-09-27 | 3 | 3 | 2 | 测试分支 v3 修正：暗流刷怪池的 skimmer 是精英（Boss� |  |
| `gameplay/tidewall` | 2026-09-27 | 2 | 1 | 3 | 围猎：结果字样按文案校准（突围写明回复 20% 生命 / |  |
| `integ` | 2026-09-27 | 4 | 4 | 3 | 整合复核分支：困难档攻击回到 1.15（tiers-cal2：1.2 时 |  |
| `tiers-cal` | 2026-09-27 | 2 | 2 | 2 | 测试分支（先云端校准再合）：3 档难度修正表初稿� |  |
| `v11-ab` | 2026-09-27 | 5 | 1 | 11 | Merge remote-tracking branch 'origin/gameplay/v11' into v11-ab |  |
| `close2` | 2026-09-29 | 2 | 2 | 2 | 收口轮 2 测试分支（先云端再合）：新目标（标准 40� |  |
| `close3` | 2026-09-29 | 2 | 2 | 2 | 收口轮 3 测试分支（先云端再合）：close2 远难于目标 |  |
| `close4` | 2026-09-29 | 2 | 2 | 2 | 收口轮 4 测试分支（先云端再合）：close3 基础上—— |  |
| `boss/par-probe` | 2026-09-30 | 3 | 3 | 3 | WIP 探针 3：新刷杂兵占比 fresh |  |
| `bot/warn-track` | 2026-09-30 | 2 | 2 | 2 | 机器人追踪段轻扣：加 bot/warn_track_boss_only（1 = 只对 B |  |
| `claude/overlay` | 2026-09-30 | 1 | 1 | 3 | WIP 覆盖层减负 ①：合批画布透明度系数 amul，非主控 |  |
| `close5` | 2026-09-30 | 2 | 1 | 3 | close5 测试分支：close4b 数值（未入 main）+ --bal 探针 +  |  |
| `close6` | 2026-09-30 | 1 | 1 | 2 | close6 测试分支：close5 数值 + Ⅳ / Ⅷ beacon_every 0.8 / 0.6 |  |
| `close6b` | 2026-09-30 | 1 | 1 | 2 | close6b 测试分支：close5 数值 + Ⅳ / Ⅷ beacon_every 0.8 / 0. |  |
| `close7` | 2026-09-30 | 1 | 1 | 2 | close7 测试分支：close6b 数值 + Ⅳ / Ⅷ beacon_every 0.8 / 0. |  |
| `ea-pack` | 2026-09-30 | 2 | 1 | 2 | prot_test test_ailments 固定用标准档修正表：断言按全局  |  |
| `ref/fix9a8` | 2026-09-30 | 1 | 1 | 7 | 参考（不合入）：9a8d3d4 被回退文件的预期状态，用� |  |
| `ui/hud-perf` | 2026-09-30 | 2 | 2 | 2 | WIP 敌人描边合成一次绘制 |  |
| `ui/manual-atk` | 2026-09-30 | 3 | 3 | 3 | WIP 选落点圈充满就画、触屏攻击键与冲刺同高 |  |
| `ui/restore-perf` | 2026-09-30 | 1 | 1 | 2 | 恢复 0566e4f（世界绘制性能）与 5470657（预警样式读 w. |  |
| `art/promo-3` | 2026-10-01 | 2 | 2 | 18 | wip3 |  |
| `fx/ground-crack` | 2026-10-01 | 2 | 2 | 5 | wip2 |  |
| `perf/drones-shield` | 2026-10-01 | 2 | 1 | 1 | WIP ② 无人机 / 护盾合批 |  |
| `perf/enemy-draw` | 2026-10-01 | 1 | 1 | 1 | WIP ① 敌人绘制缓存 + 满屏普通怪不画描边 |  |
| `perf/enemy-fast` | 2026-10-01 | 2 | 2 | 1 | WIP 普通怪快速路径：缓存 + Boss 帧条按类型 |  |
| `perf/fast-measure` | 2026-10-01 | 2 | 2 | 1 | WIP 普通怪快速路径：缓存 + Boss 帧条按类型 |  |
| `perf/hud-layers` | 2026-10-01 | 2 | 2 | 2 | wipdoc |  |
| `perf/hud-layers-measure` | 2026-10-01 | 1 | 1 | 1 | WIP HUD 分层（逐像素一致） |  |
| `perf/hud-probe` | 2026-10-01 | 1 | 1 | 1 | 探针（不合入）：HUD 分段计时 |  |
| `perf/mm-probe` | 2026-10-01 | 2 | 2 | 2 | 探针（不合入）：顺带开销 7 模式 |  |
| `probe/enemy-sim` | 2026-10-01 | 2 | 2 | 2 | 探针 v2（不合入）：细拆 query 取格 / filter、slow_mult、 |  |
| `probe/simopt-rot` | 2026-10-01 | 2 | 1 | 4 | 探针（不合入）：位置哈希 KPOSHASH + 新旧同局轮换 KSI |  |
| `ui/brightness` | 2026-10-01 | 2 | 2 | 4 | wip |  |
| `xpsrc` | 2026-10-01 | 1 | 1 | 2 | 探针（不合入）：经验来源拆分 xp_walk / xp_magnet / xp_le |  |
| `skalter-tune2` | 2026-10-11 | 1 | 1 | 3 | WIP 临时 |  |
| `body-templates` | 2026-10-15 | 1 | 1 | 8 | docs/103 像素人物体型模板：tools/body_metrics.py 量 18 干� |  |
| `body-templates2` | 2026-10-15 | 3 | 3 | 7 | wip body_metrics hair-top |  |
| `only2x` | 2026-10-15 | 2 | 2 | 2 | WIP px_lint --only2x |  |
| `probe/s7-rot` | 2026-10-15 | 4 | 2 | 6 | 探针修类型 |  |
| `rework-pq` | 2026-10-15 | 1 | 1 | 1 | docs/97 退修（10-16 用户定）：水月 f0、铃兰 f0、逻各� |  |
| `gallery-fit` | 2026-10-16 | 3 | 3 | 3 | 图鉴干员卡统一倍率 + 每人单独界面倍率（用户）：� |  |
| `roster-fit` | 2026-10-16 | 2 | 2 | 2 | 选人名册卡 64 画布人物统一倍率（用户：大小要齐） |  |
| `skill-self` | 2026-10-16 | 1 | 1 | 3 | 技能帧不照搬 PRTS（10-16 用户定）：docs/104 §3 与 docs/9 |  |
| `suz-wire` | 2026-10-16 | 1 | 1 | 1 | docs/97 铃兰技能动画接线方案（不改代码）：json 字段 |  |
| `claude/spine-run-trial` | 2026-10-20 | 1 | 1 | 1 | 记录：安洁莉娜不用换手，DL 候选不采用 |  |
| `codex/summon-alignment` | 2026-10-20 | 1 | 1 | 15 | visual: refine Mon3tr meltdown wisps slash and body gradient |  |
| `claude/camera-23-trial` | 2026-10-21 | 2 | 2 | 9 | 镜头 2/3 试玩：难度补偿 enemy/dmg_div 420→200（高手 star |  |
| `claude/gladiia-leader-hook` | 2026-10-21 | 1 | 1 | 7 | 歌蕾蒂娅队长身份：钩索钩住不拖（hookshot leader_pin_st |  |
| `claude/headhunt-design` | 2026-10-21 | 9 | 1 | 3 | 寻访样张：作战包 / 金光 / 碎光换 Codex 交付图（35587b |  |
| `claude/spine-sit-trial` | 2026-10-21 | 1 | 1 | 2 | Spine 坐姿试做：艾雅法拉坐地托腮（关键帧模式，膝� |  |
| `claude/difficulty-3tiers` | 2026-10-22 | 3 | 1 | 19 | Merge remote-tracking branch 'origin/main' into claude/difficulty-3tie |  |
| `claude/optimistic-dhawan-7e67e2` | 2026-10-22 | 2 | 2 | 1 | docs/50 §22.5：新基线（main c2a98ea5，敌人多约一半，网� |  |
| `claude/title-b` | 2026-10-22 | 1 | 1 | 6 | 【暂停 · 未完】主界面 B 版实装进行中：竖排菜单 +  |  |
| `codex/headhunt-prismatic-art` | 2026-10-22 | 70 | 69 | 23398 | art: add native prismatic headhunt rays and halo layers |  |
| `codex/headhunt-wide-reference` | 2026-10-22 | 78 | 77 | 23442 | art: combine zipper opening with stronger upward light surge |  |
| `codex/title-art-archive-20261022` | 2026-10-22 | 74 | 73 | 23482 | art: preserve retired title studies before local cleanup |  |
| `codex/title-menu-review` | 2026-10-22 | 75 | 74 | 23369 | art: remove archived rejected title studies from active files |  |
| `codex/ui-expansion-concepts-1022` | 2026-10-22 | 70 | 69 | 23408 | art: add eight out-of-run UI concept screens |  |
| `codex/ui-focus-redesign-1022` | 2026-10-22 | 71 | 70 | 23431 | art: differentiate main, settlement, cognition and settings concepts |  |
| `claude/confident-hopper-080e16` | 2026-10-23 | 2 | 2 | 7 | Spine 管线验证：move_attack 步态相位支持 16 帧（BOB 取� |  |
| `claude/optical-preview` | 2026-10-23 | 3 | 1 | 1 | Merge branch 'claude/optical-look' into claude/optical-preview |  |
| `codex/fx-unified` | 2026-10-23 | 2 | 2 | 527 | art: finish remaining FX material pass with paired texture checks |  |
| `codex/mizuki-canvas` | 2026-10-23 | 4 | 4 | 205 | art: prepare Mizuki effects on two-pixel grid |  |
| `claude/arc-noita` | 2026-10-24 | 1 | 1 | 5 | WIP 刀光第三版（Noita 粒子感，未测完；协调人：先不 |  |
| `claude/boss-phases` | 2026-10-24 | 3 | 3 | 2 | docs/142 伊祖米克全场分享加缓冲：预告 2.0–4.5 秒（� |  |
| `claude/medals-design` | 2026-10-24 | 1 | 1 | 3 | docs/134 蚀刻章（成就系统）设计稿：PRTS 查证 + 本作 3 |  |
| `codex/ui-shell` | 2026-10-24 | 15 | 15 | 235 | art(ui): add four Arknights-informed left menu studies |  |
| `claude/enemy-native` | 2026-10-25 | 2 | 1 | 13 | Merge commit '1cf4e827a' into claude/enemy-native |  |
| `claude/late-curve` | 2026-10-25 | 10 | 7 | 11 | Merge commit '53af20f11' into claude/late-curve |  |
| `claude/build-rework-v3` | 2026-10-26 | 2 | 2 | 3 | docs/163B v3：§0 合计数字与 §2 对齐 |  |
| `claude/hud-ops-perf` | 2026-10-26 | 3 | 2 | 16 | 德克萨斯刀痕绘制缓存 + 一次并批，干员技能上层 − |  |
| `claude/ios-audio-touch` | 2026-10-26 | 6 | 4 | 10 | Merge commit '327a48257' into claude/ios-audio-touch |  |
| `claude/ios-test-pkg` | 2026-10-26 | 4 | 3 | 10 | export_web：audio_unlock / orientation 两处 "\n" 被 heredoc 吞成 |  |
| `claude/meta-front` | 2026-10-26 | 2 | 1 | 2 | 认知塑造前置加强（试验 B）：攻击性Ⅰ +10%、反震 × |  |
| `claude/vigorous-robinson-efb1bf` | 2026-10-26 | 4 | 2 | 8 | 手机网页止血续：开局只读队长的干员帧条（中途入� |  |
| `codex/event-cg` | 2026-10-26 | 1 | 1 | 76 | art: prepare source-guided node icon candidates and Claude handoff |  |
| `codex/node-icons` | 2026-10-26 | 1 | 1 | 20 | art: hand off approved C route card design for Claude integration | （工作树 codex-node-icons） |
| `claude/dodge-meta` | 2026-10-28 | 1 | 1 | 1 | docs/180：认知塑造前 18 细胞改为看得见的数值（方案� |  |
| `claude/meta-lowhp-plan` | 2026-10-28 | 1 | 1 | 2 | docs/190 残血缓冲并入认知塑造（方案，待用户拍板） |  |
| `claude/mid-boss-spawn-bf0eca` | 2026-10-28 | 3 | 3 | 4 | balance：中期 Boss 在场刷怪倍率 spawn/mid_boss_rate 0.3（1.0 |  |
| `claude/mid-boss-spawn-hp` | 2026-10-28 | 4 | 4 | 4 | balance（试验）：中期 Boss 血量 hp_mid 1.3 → 1.0，配合� |  |
| `claude/boss-bench-d562fa` | 2026-10-29 | 3 | 3 | 1 | docs/170 §7.2: 偏执泡影 5b4e7c4b9（integ-1028b） |  |
| `claude/mid-boss-spawn` | 2026-10-29 | 9 | 9 | 6 | docs/177 §8：第 3 轮（照常刷 0.5 / 0.3 + 挂起补放）测试 |  |
| `claude/mid-boss-spawn-horde` | 2026-10-29 | 6 | 6 | 4 | balance（诊断）：boss/horde_defer_max 40 → 120，中期 Boss � |  |
| `claude/mid-boss-spawn-r30` | 2026-10-29 | 9 | 9 | 6 | balance（对照）：spawn/mid_boss_rate 0.3 |  |
| `claude/op-feel-audit` | 2026-10-29 | 10 | 8 | 30 | 乌尔比安 S2 后挥锚加跑动版（用户 10-29「三技能期间 |  |
| `codex/event-cg-1029` | 2026-10-29 | 1 | 1 | 12 | art: deliver six approved event CG illustrations | （工作树 ArknightsSurvivors） |
| `worktree-agent-a0394ffdc5b953d4b` | 2026-10-29 | 1 | 1 | 2 | docs/196：干员大招与连携大招设计稿（只出方案，未� |  |
| `claude/bal-cache-tests` | 2026-10-30 | 1 | 1 | 4 | Bal 读取缓存：补 clear_cache()，持有 sec / _data 引用改值 |  |
| `claude/command-point-mb` | 2026-10-30 | 7 | 2 | 16 | Merge branch 'claude/command-point' into claude/command-point-mb |  |
| `claude/final-boss-dmg-probe` | 2026-10-30 | 4 | 4 | 10 | 探针：run_diag 加 DIAG_SEEDS 多种子 |  |
| `claude/fx-strip-pilot` | 2026-10-30 | 2 | 2 | 9 | 帧条试点第二轮：pixgen gen --size（2K 精灵表装 12 帧）� |  |
| `claude/gcp-batch` | 2026-10-30 | 3 | 3 | 4 | archive.py：每项单独写清单（先写清单再删本机）、ls  |  |
| `claude/izumik-sched-probe` | 2026-10-30 | 5 | 5 | 11 | 探针：伊祖米克连携切换打点（录像剪段用） |  |
| `claude/mid-boss-spawn-1029` | 2026-10-30 | 1 | 1 | 1 | docs/177 §9：中期 Boss 战索敌方案（A 锁定 Boss / B 只打� |  |
| `claude/op-balance` | 2026-10-30 | 3 | 2 | 6 | 护盾旋钮：shield/invuln、abs_cap_hp、every_x（缺省等于旧� |  |
| `claude/spine-anim-pilot` | 2026-10-30 | 9 | 9 | 120 | 忍冬本体帧条（铃兰终结技用，ult-fx-c 要的）：op_vulp |  |
| `claude/ult-design-1030` | 2026-10-30 | 15 | 15 | 6 | 第二批特效单 §5：只交 1x 的文件命名写准 |  |
| `claude/ult-fx-c` | 2026-10-30 | 7 | 7 | 47 | 归溟幽灵鲨终结技新设计（红黑剪影弹射撕裂 + 收尾� |  |
| `claude/ult-v3-preview` | 2026-10-30 | 19 | 13 | 504 | 德克萨斯发丝网预兆拆成长短不一、带缺口、偏位偏� |  |
| `claude/ultimate-design` | 2026-10-30 | 11 | 11 | 6 | 终结技动画单补第一批 5 人本体动作（全单 22 条约 24 |  |
| `claude/vreview` | 2026-10-30 | 5 | 5 | 13 | 视觉预审：新拼接口径重跑验证（Flash low ×3）——可 |  |
| `command-point-pre-rebase` | 2026-10-30 | 4 | 1 | 14 | 指挥圆盘：「移动」保留、加「肃清」第 6 格（用户  |  |
| `claude/bullet-hitbox` | 2026-10-31 | 1 | 1 | 1 | docs/201 §9：判定放大 + 对齐 + 加层定档与配对结果；� |  |
| `claude/bullet-hitbox-probe` | 2026-10-31 | 7 | 7 | 14 | 探针：同屏 >=130 弹时的帧时（无头模拟）与峰值弹数 |  |
| `claude/e-combo-probe` | 2026-10-31 | 2 | 2 | 2 | docs/210：连携技价值测量（全开 / 只关技能连携 / 只� |  |
| `claude/izumik-planA-probe` | 2026-10-31 | 6 | 6 | 12 | 探针：伊祖米克子代存活 / 清掉用时 / 吸收、多种子 |  |
| `claude/izumik-tune-probe` | 2026-10-31 | 4 | 4 | 11 | 探针：伊祖米克子代存活 / 清掉用时 / 吸收、多种子 |  |
| `claude/izumik-tune-probe2` | 2026-10-31 | 4 | 4 | 11 | 探针：伊祖米克子代存活 / 清掉用时 / 吸收、多种子 |  |
| `claude/izumik-tune-probe3` | 2026-10-31 | 4 | 4 | 11 | 探针：伊祖米克子代存活 / 清掉用时 / 吸收、多种子 |  |
| `claude/izumik-tune-probe4` | 2026-10-31 | 4 | 4 | 11 | 探针：伊祖米克子代存活 / 清掉用时 / 吸收、多种子 |  |
| `claude/izumik-tune-probe5` | 2026-10-31 | 5 | 5 | 11 | 探针：收尾记最终 Boss 剩余血量比例 / 阶段 / 卡点 |  |
| `claude/izumik-tune-probe6` | 2026-10-31 | 6 | 5 | 439 | 探针：收尾记最终 Boss 剩余血量比例 / 阶段 / 卡点 |  |
| `claude/perf-1031` | 2026-10-31 | 2 | 2 | 5 | docs/50 §44：排序实体 / 队伍索敌 / 手机自动降档的实� |  |
| `claude/perf-fbd-top` | 2026-10-31 | 2 | 2 | 1 | docs/50 §43.1：放招窗口、skill_over、敌多的分段数据（� |  |
| `claude/ta-fx-beam-h3` | 2026-10-31 | 1 | 1 | 4 | WIP（暂缓，用户 10-31 只修 1/2/6/8/9/10）：docs/208 H3 统� |  |
| `claude/ta-fx-h4h5-wip` | 2026-10-31 | 1 | 1 | 29 | WIP（暂停，用户 10-31 收窄范围「别的先不管」）：doc |  |
| `claude/ta-review-1031` | 2026-10-31 | 1 | 1 | 2 | docs/208：美术 TA 审阅二轮（终结技 / 连携以外全部美� |  |
| `claude/ult-superflash2` | 2026-10-31 | 23 | 17 | 509 | 删掉终结技合并大伤害数字（用户 10-31「合并大伤害� |  |
| `claude/ult-v3-hex` | 2026-10-31 | 21 | 15 | 504 | 德克萨斯回马剑收尾不画斩线（用户 10-30「德克萨斯� |  |
| `claude/boss-buff-diag` | 2026-11-01 | 5 | 5 | 2 | 体检（临时）：--diagphase 修正（PackedStringArray 没有 any |  |
| `claude/boss-diag-1101` | 2026-11-01 | 3 | 2 | 22 | 体检脚本：结果改写 trial_diag.txt（云端只收 md / json /  |  |
| `claude/suspicious-ardinghelli-aeb9d1` | 2026-11-02 | 5 | 5 | 36 | docs/229 特效美术统一规范初稿 + pixelfx 公共 house.js、� |  |
| `claude/vigilant-goldstine-137edb` | 2026-11-02 | 2 | 2 | 15 | PV 小样：一遍录监视、镜头表、变速对冲击帧、拼图� |  |
| `claude/art-lead-b-a4d9fe` | 2026-11-03 | 43 | 43 | 400 | 原作特效还原公共工具 tools/ref_fx/rebuild_prefab.py（用户 |  |
| `claude/art-lead-c-7ffd26` | 2026-11-03 | 43 | 43 | 400 | 原作特效还原公共工具 tools/ref_fx/rebuild_prefab.py（用户 |  |
| `claude/art-lead-db8a48` | 2026-11-03 | 42 | 42 | 397 | pixelfx 放开版公共代码收口（协调人 11-03）：seg_skadi.p |  |
| `claude/elastic-brattain-98b1d9` | 2026-11-03 | 31 | 26 | 102 | coverage_lead：拉普兰德 fx_slash_heavy_deep 登记「不换（兜 |  |
| `claude/fx-group-a` | 2026-11-03 | 30 | 25 | 209 | 斯卡蒂涌潮水环：水柱改成簇状不等距（组长 11-03 录 |  |
| `claude/fx-group-b` | 2026-11-03 | 49 | 39 | 342 | pixelfx B 组覆盖登记：连携 11 项、铃兰九尾、流明发� |  |
| `claude/fx-group-c` | 2026-11-03 | 26 | 22 | 294 | 幽灵鲨环锯刃带压暗半阶：近白 12.5% → ≤ 12%（她的� |  |
| `claude/fx-group-d` | 2026-11-03 | 33 | 28 | 428 | Merge remote-tracking branch 'origin/claude/fx-lead-prep' into claude/ |  |
| `claude/fx-lead-prep` | 2026-11-03 | 20 | 20 | 52 | docs/239 pixelfx 特效替换本轮总结与暂停（用户 11-03「� |  |
| `claude/integ-1104` | 2026-11-03 | 1 | 1 | 220 | ci 6a5ac9d37: rerecord golden + full check |  |
| `claude/pixelfx-recorder-a92311` | 2026-11-03 | 55 | 55 | 415 | 放开版刀光弧兜底（组长 11-04，星熊暖金粗弧撞结晶� |  |
| `claude/pixelfx-ul-logos-6e71ef` | 2026-11-03 | 40 | 40 | 394 | pixelfx 放开版辅助挂点（美术组 C 请求，浊心斯卡蒂� |  |
| `claude/pixelfx-ul-lumen-75b989` | 2026-11-03 | 42 | 42 | 397 | pixelfx 放开版公共代码收口（协调人 11-03）：seg_skadi.p |  |
| `claude/terrain-block-1104` | 2026-11-03 | 2 | 2 | 9 | docs/241：开关 0 TRACE 与基线逐行一致；云端配对 m0 58� |  |
| `claude/tip-cards-1103` | 2026-11-03 | 1 | 1 | 4 | 首遇提示卡重做成紧凑编辑式（docs/219 §7，11-03 用户� |  |
| `claude/ulpianus-run-1103` | 2026-11-03 | 32 | 27 | 309 | Merge remote-tracking branch 'origin/claude/fx-lead-prep' into claude/ |  |
| `claude/wisadel-s3-run-1103` | 2026-11-03 | 37 | 30 | 434 | Merge remote-tracking branch 'origin/claude/fx-lead-prep' into claude/ |  |
| `claude/wonderful-williamson-8e6cf0` | 2026-11-03 | 27 | 24 | 547 | 组 E 整套替换：docs/237 §5 62 / 62 覆盖（52 行换 pixelfx f |  |
| `codex/late-clarity` | 2026-11-03 | 3 | 3 | 26 | Document measured clarity results and verified cloud checks |  |
| `codex/pixelfx-ul-irene` | 2026-11-03 | 38 | 38 | 423 | docs: clarify old effects are reference for new pixelfx motion |  |
| `codex/pixelfx-ul-siege` | 2026-11-03 | 37 | 37 | 423 | art: prototype Siege branching impact and physical debris |  |
| `claude/fervent-aryabhata-64c4ae` | 2026-11-04 | 1 | 1 | 9 | WIP 艾雅法拉终结技录音候选（清理工作树前保存） |  |
| `claude/module-branch` | 2026-11-04 | 1 | 1 | 2 | docs/249 模组分支方案：精二二选一原作模组（清群 / � |  |
| `claude/monster-fx-pilot` | 2026-11-04 | 78 | 78 | 424 | 怪物美术风格统一试点（协调人 11-04，用户睡前指令� |  |
| `claude/pixelfx-ul-angelina-claude-884335` | 2026-11-04 | 101 | 94 | 596 | 安洁莉娜 px_ul finish 加 light: false（总组长 11-04：冲击� |  |
| `claude/pixelfx-ul-exusiai-saria` | 2026-11-04 | 116 | 105 | 706 | 能天使 / 塞雷娅登记终结技 finish 全关（去公共烟块 / |  |
| `claude/pixelfx-ul-eyjafjalla-claude-73a000` | 2026-11-04 | 97 | 90 | 638 | 艾雅法拉二审两处 + 起手 / E0 加大（组长 C 11-04，5d283 |  |
| `claude/pixelfx-ul-gladiia-claude-3ce9d6` | 2026-11-04 | 112 | 102 | 689 | 歌蕾蒂娅终结技放开版去掉自己挂的光学光（组长 B 1 |  |
| `claude/pixelfx-ul-hoshiguma` | 2026-11-04 | 113 | 102 | 607 | 星熊放开版按组长 11-04 重录审：终结技放开版不画盾 |  |
| `claude/pixelfx-ul-irene-claude-4be18c` | 2026-11-04 | 112 | 102 | 653 | 艾丽妮 px_ul：finish.light = false（终结技冲击不点公共� |  |
| `claude/pixelfx-ul-kaltsit-claude-f7a041` | 2026-11-04 | 93 | 86 | 594 | 凯尔希终结技爆团：晶块走弯路（直线三条过不了放� |  |
| `claude/pixelfx-ul-lappland` | 2026-11-04 | 97 | 89 | 641 | 拉普兰德终结技剑气帘（组长 11-04 审录像：等距平行 |  |
| `claude/pixelfx-ul-logos` | 2026-11-04 | 112 | 102 | 733 | 逻各斯（总组长 11-04 第三次重录审）：终结技咒域墨 |  |
| `claude/pixelfx-ul-lumen` | 2026-11-04 | 107 | 98 | 692 | Merge remote-tracking branch 'origin/claude/pixelfx-unleashed-skadi' i |  |
| `claude/pixelfx-ul-mizuki-claude-58e2be` | 2026-11-04 | 103 | 96 | 642 | Merge commit '455e32a96' into claude/pixelfx-ul-mizuki-claude-58e2be |  |
| `claude/pixelfx-ul-siege-claude-71513f` | 2026-11-04 | 105 | 97 | 645 | 推进之王放开版实机审片返修（总组长 11-04）：锤击� |  |
| `claude/pixelfx-ul-skalter` | 2026-11-04 | 131 | 116 | 596 | 浊心斯卡蒂终结技领域花纹（fx_ult_skalter_domain_back_sea  |  |
| `claude/pixelfx-ul-specter-claude-8b014b` | 2026-11-04 | 105 | 95 | 682 | 归溟幽灵鲨终结技巨锯（总组长 11-04 实机审）：盘身 |  |
| `claude/pixelfx-ul-suzuran-cfb729` | 2026-11-04 | 117 | 104 | 765 | 铃兰放开版大狐火贯穿（总组长 11-04：鱼群里十几团� |  |
| `claude/pixelfx-ul-texas` | 2026-11-04 | 107 | 98 | 573 | 德克萨斯二审三处（组长 11-04，合 7c90006ab 后）：终� |  |
| `claude/pixelfx-ul-ulpianus-claude-b33722` | 2026-11-04 | 95 | 85 | 692 | 乌尔比安放开版终结技返修（总组长 11-04 实机审）： |  |
| `claude/pixelfx-ul-wisadel-claude-01778d` | 2026-11-04 | 118 | 109 | 643 | 维什戴尔终结技帧条重导：原作层关掉，只剩手画暗� |  |
| `claude/pixelfx-unleashed-skadi` | 2026-11-04 | 82 | 82 | 418 | 斯卡蒂去匀称圆环（总组长 11-04 实机审，斯卡蒂口径 |  |
| `codex/battle-hud-mockup-1104` | 2026-11-04 | 1 | 1 | 3 | docs(art): deliver battle HUD and ultimate targeting mockup |  |
| `codex/pixelfx-ul-angelina` | 2026-11-04 | 39 | 39 | 576 | WIP 删除工作树前保存（Codex pixelfx 已作废） |  |
| `codex/pixelfx-ul-eyjafjalla` | 2026-11-04 | 10 | 10 | 173 | WIP 删除工作树前保存（Codex pixelfx 已作废） |  |
| `codex/pixelfx-ul-gladiia` | 2026-11-04 | 40 | 40 | 509 | WIP 删除工作树前保存（Codex pixelfx 已作废） |  |
| `codex/pixelfx-ul-kaltsit` | 2026-11-04 | 38 | 38 | 429 | WIP 删除工作树前保存（Codex pixelfx 已作废） |  |
| `codex/pixelfx-ul-mizuki` | 2026-11-04 | 10 | 10 | 198 | WIP 删除工作树前保存（Codex pixelfx 已作废） |  |
| `codex/pixelfx-ul-specter_unchained` | 2026-11-04 | 38 | 38 | 448 | WIP 删除工作树前保存（Codex pixelfx 已作废） |  |
| `codex/pixelfx-ul-ulpianus` | 2026-11-04 | 38 | 38 | 2097 | WIP 删除工作树前保存（Codex pixelfx 已作废） |  |
| `codex/pixelfx-ul-wisadel` | 2026-11-04 | 38 | 38 | 431 | WIP 删除工作树前保存（Codex pixelfx 已作废） |  |
| `codex/skadi-attack-readability` | 2026-11-04 | 82 | 82 | 418 | 斯卡蒂去匀称圆环（总组长 11-04 实机审，斯卡蒂口径 |  |
| `worktree-agent-af32dd337c5889f99` | 2026-11-04 | 1 | 1 | 2 | WIP op_dummy 改动（清理工作树前保存） |  |
| `claude/dreamy-booth-8c319e` | 2026-11-05 | 2 | 1 | 11 | 【特效】艾丽妮终结技试点：收尾斩击后补崩解（11-0 |  |
| `claude/fx-canon-pilot-009b7c` | 2026-11-05 | 2 | 2 | 23 | 配方第二组 v2（docs/245 §6.4，用户退回「冲击力不如� |  |
| `codex/prts-entry` | 2026-11-05 | 1 | 1 | 9 | docs: deliver PRTS boot and short gallery motion demos |  |
| `fxaudit/gladiia` | 2026-11-05 | 1 | 1 | 3 | fx audit probe v2 on gladiia |  |
| `fxaudit/kaltsit` | 2026-11-05 | 1 | 1 | 3 | fx audit probe v2 on kaltsit |  |
| `fxaudit/logos` | 2026-11-05 | 1 | 1 | 3 | fx audit probe v2 on logos |  |
| `fxaudit/mizuki-before` | 2026-11-05 | 1 | 1 | 3 | Revert "水月光感 / 粒子感补齐（docs/270）：命中点白芯 |  |
| `fxaudit/skalter` | 2026-11-05 | 1 | 1 | 3 | fx audit probe v2 on skalter |  |
| `fxaudit/texas` | 2026-11-05 | 1 | 1 | 3 | fx audit probe v2 on texas |  |
| `fxaudit/texas-pre` | 2026-11-05 | 2 | 2 | 3 | Revert "德克萨斯光感补齐（docs/270 §5）：命中斩痕白� |  |
| `fxaudit3/mizuki` | 2026-11-05 | 1 | 1 | 1 | fx audit v3 on mizuki |  |
| `fxaudit3/siege` | 2026-11-05 | 1 | 1 | 1 | fx audit v3 on siege |  |
| `fxaudit3/skalter` | 2026-11-05 | 1 | 1 | 1 | fx audit v3 on skalter |  |
| `ultinv/integ` | 2026-11-05 | 1 | 1 | 2 | ult inventory tool v2 |  |
| `ultinv/wisadel` | 2026-11-05 | 1 | 1 | 2 | ult inventory tool on wisadel |  |
| `backup/integ-1105-texas-head` | 2026-11-06 | 2 | 1 | 19 | 合入后导入：德克萨斯斩肉音 .import uid 规范化、补交 |  |
| `claude/boss-fx-1107` | 2026-11-06 | 3 | 3 | 5 | docs/289 Boss 美术 pixelfx 盘点 + 塑路者「订正」试点效� |  |
| `claude/boss-readable` | 2026-11-06 | 2 | 2 | 3 | docs/277：11-06 用户判旧版更好看，未采用 |  |
| `claude/epic-lalande-09af3d` | 2026-11-06 | 1 | 1 | 1 | docs/271 §7：11-06 用户定铃兰终结技保留原版（试做版� |  |
| `claude/evidence-magnet-1106` | 2026-11-06 | 1 | 1 | 2 | 取证（不合 main）：--dropmagnet 掉两个磁铁 |  |
| `claude/objective-diffie-195334` | 2026-11-06 | 3 | 3 | 1 | docs/265：11-06 用户定凯尔希终结技保留原版（换色版� |  |
| `claude/pxplane-siege-2a54d6` | 2026-11-06 | 10 | 6 | 4 | docs/264 §10：推进之王终结技配色对齐 + 叠加（原版好 |  |
| `claude/pxplane-skalter-072b9b` | 2026-11-06 | 5 | 5 | 1 | 浊心斯卡蒂终结技保留原版（11-06 用户定）：撤回配� |  |
| `claude/pxplane-specter_unchained` | 2026-11-06 | 5 | 4 | 637 | 归溟幽灵鲨终结技转平面撤回（用户 11-06「归溟幽灵� |  |
| `claude/pxplane-ulpianus` | 2026-11-06 | 2 | 1 | 1384 | docs/266 §21：乌尔比安终结技 11-06 用户定保留原版，� |  |
| `claude/suzuran-ult-px-shelved` | 2026-11-06 | 3 | 2 | 1391 | docs/271 §7：铃兰终结技配色对齐 + 最大那一下补强（G |  |
| `claude/trusting-noyce-fcd52d` | 2026-11-06 | 10 | 6 | 2126 | ult_lp_side_gif.py 加 --mp4：整屏并排、按冲击帧对齐、声 |  |
| `shelved/skalter-ult-1106` | 2026-11-06 | 4 | 4 | 15 | docs/260 §9–10：光感补齐与歌域以队长为中心的验收� |  |
| `shelved/specter-ult-px` | 2026-11-06 | 4 | 3 | 639 | 归溟幽灵鲨终结技转平面：地裂网改冰蓝冷成深海暗� |  |
| `claude/ult-names-1107` | 2026-11-07 | 1 | 1 | 1 | docs/316 终结技 / 连携技改名方案：40 个名字 + 钩与锚� |  |
| `codex/event-cg-detail-1107` | 2026-11-07 | 3 | 3 | 0 | art: withdraw unused event CG trials |  |
| `claude/beacon-ring-fix` | 2026-11-08 | 2 | 2 | 2 | 灯标驱散环 / 点燃扩环改美术像素格 3 格环带（11-08 i |  |
| `claude/mobile-fps-1108` | 2026-11-08 | 3 | 2 | 3 | docs/319 §11：后期帧率——Boss 预读、仿真 CPU 拆账（� |  |
| `claude/ult-cue-audition` | 2026-11-08 | 2 | 2 | 2 | 终结技提示音试听第三轮：现成整声（原作界面音 gen |  |
| `codex/mobile-frame-architecture-1107` | 2026-11-08 | 1 | 1 | 1 | docs: hand mobile memory and frame findings to Claude | （工作树 codex-mobile-frame-architecture-1107） |
| `claude/relic-softcap-1109` | 2026-11-09 | 2 | 2 | 12 | 攻速生效核验（11-09 用户）：tools/aspd_probe.py + op_dummy_ |  |
| `claude/ui-sfx` | 2026-11-09 | 2 | 2 | 1 | 界面音效试听改 Sonniss 为主（用户补充）：每类 3 个  |  |
| `codex/bad-guy-arrival` | 2026-11-10 | 1 | 1 | 1 | Hand off the 75-second PV edit and RI-01 opening to Claude | （工作树 codex-bad-guy-arrival） |
| `codex/growth-audit-1109` | 2026-11-10 | 5 | 5 | 6 | 复现后期队长与队友急死并验证逐弹撤回候选 | （工作树 codex-growth-audit-1109） |
| `codex/startup-loading` | 2026-11-10 | 1 | 1 | 4 | Keep Toy download and WASM decoding responsive during startup | （工作树 codex-startup-loading） |
| `codex/web-return-handshake` | 2026-11-10 | 2 | 1 | 3 | 局间返回时让三只水母在合成线程浮动 | （工作树 codex-web-return-handshake） |
| `claude/admiring-tharp-973cee` | 2026-11-11 | 2 | 2 | 10 | 终结技音效文档改号 docs/332 → docs/333（332 已被手机� |  |
| `claude/nervous-colden-7e084e` | 2026-11-11 | 1 | 1 | 1 | 手机指挥圆盘重排：说明挪到圆盘左侧、圆盘按高度� |  |
| `claude/pv-music-1111` | 2026-11-11 | 1 | 1 | 2 | docs/334 宣传片配乐重做：深海线配乐调研 + 七段曲式  |  |
| `tmp/late-fps-ab-1111` | 2026-11-11 | 2 | 2 | 4 | TMP 贴地层细分轮换（不合入） |  |
| `claude/balance-tune-1112-c1` | 2026-11-12 | 1 | 1 | 1 | 试验 c1：认知后段节点降强度（只测，不合） |  |
| `claude/balance-tune-1112-c2` | 2026-11-12 | 1 | 1 | 1 | 试验 c2：认知后段节点降强度（只测，不合） |  |
| `claude/balance-tune-1112b-noboss` | 2026-11-12 | 1 | 1 | 1 | 试验：高压去掉 Boss 生命 / 预警两条（只测，不合） |  |
| `claude/balance-tune-1112b-nolamp` | 2026-11-12 | 1 | 1 | 1 | 试验：高压去掉灯火 / 灯油 / 源石锭三条（只测，不� |  |
| `claude/optical-lite-shots` | 2026-11-12 | 2 | 2 | 5 | docs/332 §3.6：光学降一档对照结果（画面几乎无差、� |  |
| `claude/pv-ref-1112` | 2026-11-12 | 3 | 3 | 2 | docs/336：补拆原作昨日海 / 六周年 PV 的蚀刻章镜头，� |  |
| `claude/native-hotspots-1113` | 2026-11-13 | 5 | 4 | 26 | docs/342：三块热点原生化试验结论（不推广）+ 00_index  |  |
| `claude/pv-rec-gcp-1112` | 2026-11-13 | 1 | 1 | 3 | PV 第三批实机录制上 GCP：pv_rec_late.gd（逐帧指标 / 击� |  |
| `claude/practical-yalow-11db4a` | 2026-11-14 | 14 | 14 | 8 | 封面 16:9 母版（人物与字在 4:3 安全区，4:3 正中裁）+ |  |
| `claude/pv-cut-87a904` | 2026-11-14 | 49 | 47 | 56 | WIP：PV 片头脚本留存（清理工作树前） |  |
| `claude/evmore-base` | 2026-11-16 | 1 | 1 | 1 | 【批跑基准】main e6ab2c50f + 记录 cross_picks（只作事件� |  |
| `claude/dreamy-noyce-694fbb` | 2026-11-17 | 5 | 5 | 0 | 【方案】撤回 docs/356：新作文档不和幸存者的文档混� |  |
| `claude/bond-v2-3648b3` | 2026-11-19 | 34 | 33 | 48 | 【存档】bond-v2 工作树清理前留下未提交的 docs/314 改� |  |

### 3c. 萨米在途（31 条，按 §2 顺序；子分支随包含者合入）

| 分支 | 最后提交 | 领先 main | cherry + | 改动文件 | 最后一条提交 | 备注 |
|---|---|---|---|---|---|---|
| `claude/hidden-ops` | 2026-11-25 | 2 | 2 | 10 | 【发布】修 drop_hidden_ops 误删共用 data_operator.gd：只删 | 顺序 1（工作树 hidden-ops） |
| `claude/auto-red-fix` | 2026-11-26 | 2 | 2 | 6 | 【测试】main 上另三项红灯：全是暂不上线干员的半� | 顺序 2（工作树 stoic-joliot-55c51a） |
| `claude/theme-toggle` | 2026-11-26 | 16 | 16 | 32 | 【主题】切换主题界面手机横屏字放大（逻辑高 < 640  | 顺序 3（工作树 theme-toggle） |
| `claude/sami-boss-design-499a9f` | 2026-11-26 | 25 | 24 | 6 | 【文档】docs/393 §11.2 利刃 / 游荡者改写（用户 11-26「 | 顺序 4 |
| `claude/sami-night-integ` | 2026-11-26 | 75 | 66 | 75 | Merge branch 'claude/sami-enemy-data' into claude/sami-night-integ | 顺序 5 |
| `claude/sami-midboss-v2` | 2026-11-26 | 41 | 39 | 54 | 【数值】萨米中期 Boss 加强（11-26 用户批）：新旋钮  | 顺序 6（工作树 sami-boss-design-499a9f） |
| `claude/sami-canon-names` | 2026-11-25 | 44 | 42 | 68 | 【文档】docs/413 §7.1 引用节号更正（390 §9） | 顺序 7（工作树 sami-canon-names） |
| `claude/sami-term-clean` | 2026-11-25 | 47 | 45 | 82 | 【文案】萨米选难度页去掉「普通敌人的寒霜、束缚� | 顺序 8（工作树 sami-ui-design-ed2eca） |
| `claude/sami-difficulty-bg` | 2026-11-25 | 57 | 55 | 106 | 【界面】萨米选难度页换冰湖剖面（11-25 用户定方向  | 顺序 9 |
| `claude/sami-ui-impl` | 2026-11-25 | 45 | 43 | 75 | 【界面】密文板演示录像（--totemdemo）改走面板宣告� | 顺序 10 |
| `claude/sami-enemy-sprites` | 2026-11-25 | 39 | 36 | 523 | 【文档】萨米 Boss 特效像素格体检（docs/399 §11.2）：� | 顺序 11（工作树 kind-dijkstra-f3682b） |
| `tmp/sami-fx-rec8` | 2026-11-26 | 130 | 120 | 629 | 【特效】克雷松扇形预警改暗紫半透花瓣往外 | 顺序 12 |
| `claude/sami-snow-atmos` | 2026-11-26 | 12 | 11 | 53 | 【WIP·不合 main】萨米雪原氛围加强：地面 grade 压暗� | 顺序 13（工作树 sami-map-art-b5888f） |
| `claude/sami-kingdom-fx` | 2026-11-21 | 24 | 24 | 13 | 【文档】docs/400 §4 v16 路径修正 | 顺序 14 |
| `claude/typhon-fx-redo-aff7cf` | 2026-11-24 | 37 | 36 | 88 | 【干员】提丰：修跑步与边跑边射帧条（rig 里空的 bo | 顺序 15（工作树 typhon-fx-redo-aff7cf） |
| `claude/sbell2-fx-334712` | 2026-11-24 | 30 | 29 | 99 | 【干员】圣聆初雪 S3 雪旋涡半径改为实际开阵半径（ | 顺序 16（工作树 sbell2-fx-334712） |
| `claude/amazing-swartz-3552cc` | 2026-11-26 | 14 | 14 | 94 | 【文档】docs/415 §8.3：第 5 步终结技按编队读的验证� | 顺序 17（工作树 amazing-swartz-3552cc） |
| `claude/kind-dijkstra-f3682b` | 2026-11-20 | 8 | 8 | 258 | 【美术】萨米敌人像素尺度统一到水月：@2x 改为 1 倍 | ⊂ sami-enemy-sprites |
| `claude/op-sbell2` | 2026-11-21 | 9 | 9 | 81 | 【文档】docs/403 §8 来源拆分改为实测值 | ⊂ sbell2-fx（工作树 upbeat-khorana-a82ad7） |
| `claude/op-typhon` | 2026-11-22 | 14 | 13 | 65 | 【文档】docs/404 §6–§7：提丰原作客户端特效拆解（2 | ⊂ typhon-fx-redo（工作树 sleepy-margulis-287fe6） |
| `claude/sami-enemy-data` | 2026-11-26 | 58 | 56 | 50 | 【文档】docs/392 §18：意志震落改招式与测试台（samibe | ⊂ sami-night-integ（工作树 upbeat-montalcini-b732a9） |
| `claude/sami-enemy-fx` | 2026-11-26 | 105 | 98 | 579 | 【特效】萨米 Boss 弹体按样板 v3 进游戏（用户 11-26 � | ⊂ tmp/sami-fx-rec7 → rec8 |
| `claude/sami-loading-bg` | 2026-11-25 | 44 | 42 | 75 | 【界面】萨米进局载入页换生图底图（用户 11-25 定方 | ⊂ sami-difficulty-bg |
| `claude/sami-map-art-b5888f` | 2026-11-20 | 1 | 1 | 3 | 【文档】docs/396 萨米地图美术：原作七层战斗地图调� | ⊂ sami-snow-atmos |
| `claude/sami-map-art-wip` | 2026-11-25 | 11 | 10 | 49 | 【文档】docs/396 §11 萨米载入页底图（方向 B、3 格像� | ⊂ sami-snow-atmos |
| `claude/sami-own-tables` | 2026-11-26 | 49 | 47 | 75 | 【文档】docs/414 §5.5 18 细胞拉回三轮记录：根因是萨� | ⊂ sami-night-integ |
| `claude/sami-sand-arena` | 2026-11-26 | 42 | 40 | 56 | 【画面】时光之沙：雪地需排序的小景物（冰晶花 / � | ⊂ tmp/sami-fx-rec7 → rec8 |
| `claude/sami-terms` | 2026-11-25 | 40 | 38 | 50 | 【文案】萨米路径「大群」改「敌群来袭」（大群是� | ⊂ sami-difficulty-bg / sami-ui-impl |
| `claude/sami-title-bg` | 2026-11-25 | 56 | 54 | 101 | 【界面】萨米标题页角兽更像活的（11-25 用户：转身� | ⊂ sami-difficulty-bg |
| `claude/upbeat-montalcini-b732a9` | 2026-11-19 | 9 | 9 | 4 | 【文档】docs/392 记用户 11-19 定：加破冰者（高阶）、 | ⊂ sami-night-integ |
| `tmp/sami-fx-rec7` | 2026-11-26 | 124 | 114 | 628 | 【特效】稳定设施金色描边改用花苞白剪影染金放大� | 补丁全在 tmp/sami-fx-rec8（rec8 是它的新版）（工作树 mystifying-bartik-640677） |

## 4. 拿不准（4 条）

| 分支 | 最后提交 | 领先 main | cherry + | 改动文件 | 最后一条提交 | 备注 |
|---|---|---|---|---|---|---|
| `codex/art` | 2026-11-09 | 96 | 93 | 32367 | 美术：交付 20 名干员战绩分享卡正面像素头像 | 1.5 GB 源 zip，永不合 main、不推；codex 交付经评审摘提交（工作树 codex-art） |
| `claude/happy-mclaren-03f2ae` | 2026-11-19 | 25 | 22 | 530 | 【特效】令：清平 / 逍遥拉到两极（11-19 用户「清平� | 令 特效（fx-ling 会话，11-19），用户没说「合」；令属界园主题，暂不进萨米 |
| `claude/toy-inherit-follow` | 2026-11-22 | 2 | 2 | 2 | 【文档】docs/406 改通用继承码：每个主题 Toy 都能生� | docs/406 Toy 继承码（纯文档 2 提交），等用户定继承码方案 |
| `claude/sami-ui-design-ed2eca` | 2026-11-25 | 10 | 10 | 15 | 【文档】docs/397 §8.6 萨米文字换原作字形（官方 FarNor | 萨米界面设计稿 docs/397 §8–§9（纯文档，落后 main 171），等萨米界面会话确认后单摘 |

## 5. 工作树清单（E 盘）

实测：带 `game/.godot` 导入缓存的工作树约 1.0 GB（amazing-swartz 1043 MB、bold-lewin 960 MB），不带的约 0.7 GB（只算跟踪文件）。应用统计 `.claude/worktrees` 下应用建的 16 个共 13.1 GB。

### 5.1 `.claude/worktrees/`（18 个，实测共 19.2 GB）

| 工作树 | 分支 | 约 | 会话 | 分支类 | 建议 |
|---|---|---|---|---|---|
| amazing-swartz-3552cc | claude/amazing-swartz-3552cc | 1.02 GB | 干员代码拆分（在用） | c #17 | 留到合入 |
| bold-lewin-e009b9 | claude/deepsea-hard-1126 | 0.94 GB | 水月难度加强（空闲） | 已在 main | **可删**（分支已进 main） |
| confident-ramanujan-c25a81 | 本会话 | 0.79 GB | 本会话 | — | 本会话结束后删 |
| happy-mclaren-03f2ae | claude/happy-mclaren-03f2ae | 0.96 GB | 令 特效（空闲） | d | 等用户定令特效 |
| hidden-ops | claude/hidden-ops | 1.38 GB | 无在用会话 | c #1 | 合后删 |
| kind-dijkstra-f3682b | claude/sami-enemy-sprites | 0.94 GB | 新干员美术（空闲） | c #11 | 合后删 |
| mystifying-bartik-640677 | tmp/sami-fx-rec8 | 0.95 GB | 画面减负（**在跑**） | c #12 | 留 |
| sami-boss-design-499a9f | claude/sami-midboss-v2 | 0.94 GB | 萨米 Boss（**在跑**） | c #6 | 留 |
| sami-canon-names | claude/sami-canon-names | 0.79 GB | 无在用会话 | c #7 | 合后删 |
| sami-map-art-b5888f | claude/sami-snow-atmos | 1.14 GB | 萨米地图美术（空闲） | c #13 | 合后删 |
| sami-ui-design-ed2eca | claude/sami-term-clean | 0.94 GB | 萨米界面（空闲） | c #8 | 合后删 |
| sbell2-fx-334712 | claude/sbell2-fx-334712 | 1.45 GB | 无在用会话 | c #16 | 合后删 |
| sleepy-margulis-287fe6 | claude/op-typhon | 1.87 GB | 提丰设计（空闲） | c（⊂ typhon-fx-redo） | **可删**：分支已被 typhon-fx-redo 包含，会话确认无未提交改动即可 |
| stoic-joliot-55c51a | claude/auto-red-fix | 0.93 GB | 玩家反馈 11-19（空闲） | c #2 | 合后删 |
| theme-toggle | claude/theme-toggle | 0.95 GB | 无在用会话 | c #3 | 合后删 |
| typhon-fx-redo-aff7cf | claude/typhon-fx-redo-aff7cf | 1.37 GB | 无在用会话 | c #15 | 合后删 |
| upbeat-khorana-a82ad7 | claude/op-sbell2 | 0.94 GB | 圣聆初雪设计（空闲） | c（⊂ sbell2-fx） | **可删**（同 sleepy-margulis） |
| upbeat-montalcini-b732a9 | claude/sami-enemy-data | 0.94 GB | 萨米调研（空闲） | c（⊂ sami-night-integ） | **可删**（同上） |

另有约 20 个散落文件（`ai.log / cen*.py / exp*.log …`，各 < 1 MB）和一个指向 F 盘的 `Claude outputs` 链接，可顺手清。

### 5.2 `.worktrees/`（Codex，9 个，约 8.5 GB）

| 工作树 | 分支 | 约 | 分支类 | 建议 |
|---|---|---|---|---|
| codex-art | codex/art | 2.1 GB+ | d（永不合 main） | 留 |
| codex-midboss-atlas | codex/midboss-atlas | 0.7 GB | a | **可删** |
| codex-mobile-type-settlement | codex/mobile-type-settlement | 0.7 GB | a | **可删** |
| codex-bad-guy-arrival | codex/bad-guy-arrival | 1.0 GB | b（11-10） | 打标签后可删 |
| codex-growth-audit-1109 | codex/growth-audit-1109 | 1.0 GB | b（11-10） | 同上 |
| codex-mobile-frame-architecture-1107 | codex/mobile-frame-architecture-1107 | 1.0 GB | b（11-08） | 同上 |
| codex-node-icons | codex/node-icons | 0.6 GB | b（10-26） | 同上 |
| codex-startup-loading | codex/startup-loading | 0.7 GB | b（11-10） | 同上 |
| codex-web-return-handshake | codex/web-return-handshake | 1.0 GB | b（11-10） | 同上 |

（`codex/event-cg-1029` 的工作树在 C 盘 `~/.codex/worktrees`，不占 E 盘。）

删工作树前每个先 `git -C <工作树> status --short` 确认没有未提交改动；有的先报对应会话。

## 6. E 盘其他大户

E 盘 334 GB，已用 282 GB、剩 53 GB。`E:\ArknightsSurvivors` 整个 77.3 GB。项目以外最大的是个人目录（`xwechat_files` 129 GB、`download_cake` 16 GB、`python` 11 GB、`修好` 10 GB、`desktop` 9 GB、`tmp` 4.5 GB …），不属本项目、不动，只供用户参考。项目内：

| 位置 | 大小 | 说明 |
|---|---|---|
| `.git` | 29.5 GB | 主包 22.9 GB；**11-12 的 cruft 包 7.6 GB**（全是不可达对象）；松散对象 0.29 GB。`gc.pid` 是 11-20 遗留，现在没有 gc 在跑 |
| `.claude/worktrees/` | 19.2 GB | §5.1 |
| `.worktrees/` | 约 8.5 GB | §5.2 |
| `build/` | 7.2 GB | 121 个子目录，见 §6.2 |
| `dist/` | 0.15 GB | |
| `E:\ArknightsSurvivors_archive` | 0.29 GB | 10-24 的旧归档 |
| `Claude outputs` | 0 | 已是指向 `F:\ArknightsSurvivors_outputs` 的链接 |

### 6.1 现在就能清（预计约 13 GB）

| 项 | 省 | 风险 |
|---|---|---|
| `git prune --expire=1.day.ago` | 0.3 GB | 无（规矩允许） |
| 删 bold-lewin（分支已进 main） | 1.0 GB | 无 |
| 删 sleepy-margulis / upbeat-khorana / upbeat-montalcini（分支被别的分支包含） | 3.8 GB | 先问对应会话有无未提交改动 |
| 删 codex 的 a / b 类 8 个工作树 | 6.4 GB | 先 status；b 类先打标签 |
| `build/` 一次性产物：`_perfweb` 0.92、`fx_read` 0.46、`totem_rec` 0.30、`theme_pick_mock` 0.29、`typhon_fx2` 0.29、`totem_impl` 0.27、`sami_impl_shots` 0.04 等 | 约 2.6 GB | 都是录像 / 量测 / 样张；属在途会话的（totem_* 萨米、typhon_fx2 提丰）先问会话 |
| `build/check_cache` 0.43、`build/parity_cache` 0.08 | 0.5 GB | 缓存，删了下次重建 |
| 移到 F 盘：`build/ak_src` 1.18、`ark_ref` 0.15、`arkvoice_ml` 0.18、`arkvoice` 0.02 | 1.5 GB | 原作参照素材；移后在原处留说明或改工具路径 |

不建议动：`build/release` 0.68（发版包，百度云手传要用最近一版）、`build/_export` 0.56 / `_web` 0.33 / `_import_cache` 0.29（ship 提速用的导出与导入缓存）、`build/toy` 0.08、`build/trace_cache`。

### 6.2 萨米合完后（预计再省约 13 GB）

c 类合入 main 后，§5.1 里 13 个「合后删」工作树全部可删。

### 6.3 `.git` 重新打包（预计 7.6 GB 以上，要用户点头）

- cruft 包只能靠重新打包去掉；`git repack -d --cruft --cruft-expiration=1.day.ago` 会把 22.9 GB 可达对象重写一遍，**要约 23 GB 临时空间**（11-20 差点爆盘就是这一步）。条件：§6.1 / §6.2 清完、E 盘剩 ≥ 60 GB、全机安静（没有会话在提交 / 合并）时做。
- b 类分支若按建议打 `archive/*` 标签，提交仍可达，**不省空间**；要省空间就直接删不打标签（之后 2 周 reflog 过期即不可达）。这一条交用户选：留历史（标签）还是省空间。
- `codex/art` 的 1.5 GB 源 zip 只要分支在就一直可达；若要省，需把 zip 移到 F 盘后在 codex/art 上删掉并重写历史——不建议，列出备查。

## 7. 待协调人 / 用户定

1. a 类 41 条直接删？
2. b 类 244 条：打标签后删（留历史，不省盘），还是直接删（省盘）？
3. §6.1 各项：哪些现在清（需要问的会话：萨米 totem / 提丰 / 圣聆初雪 / 萨米调研 / 提丰设计）。
4. §2 萨米合入顺序；#12、#16、#17 先让对应会话 rebase。
5. §6.3 重新打包的时机。

## 8. 后续（不在本次范围）

- `tools/elite_moment_shots.py`、`late_game_diag*.py`、`late_read*.py` 缺省输出 `docs/assets/`（已删目录），改缺省到 `build/`。
- `docs/41` §4.6 历史待派队列已过时，可删。

## 9. 执行记录（11-27，用户经协调人授权）

- 删本地分支 243 条（a 类 + b 类，排除 `claude/sami-*`、`codex/*`、`ci/*`、theme-toggle、hidden-ops、amazing-swartz、本会话、所有挂着工作树的）；不打标签、远端未动。留底 `build/branch_tombstone_1127.txt`（分支名 + 提交号，找回：`git branch <名> <提交号>`）。
- 删工作树 5 个：bold-lewin（deepsea-hard 已进 main）、sleepy-margulis（op-typhon ⊂ typhon-fx-redo）、upbeat-khorana（op-sbell2 ⊂ sbell2-fx；未跟踪的 `tools/sbell2_solo_report.py` 备份在 `F:\ArknightsSurvivors_outputs\worktree_leftovers_1127\`）、codex-midboss-atlas、codex-mobile-type-settlement（a 类）。分支本身保留。
- build/：删 `fx_read`、`check_cache`；`typhon_fx2 / totem_rec / totem_impl / theme_pick_mock / sami_impl_shots` 校验后移到 `F:\ArknightsSurvivors_outputs\build_moved_1127\`。`_perfweb`（全是 11-25 后的）、`ak_src / ark_ref / arkvoice* / parity_cache`（工具按路径读）保留。
- `git prune --expire=1.day.ago` + `git worktree prune`；没跑 gc / repack。
- E 盘可用 52.7 → 60.3 GB（释放约 7.6 GB）。没达到 13 GB：Codex b 类 6 个工作树（codex/* 不动）和萨米合完后的工作树还没清，`.git` cruft 包 7.6 GB 要重新打包。
