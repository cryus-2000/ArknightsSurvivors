# 规格卡 · 测试与验收（现行口径，11-30）

> 来源：36 §1–§3 / §7、204、29、308、177、80；记忆 test-dedup-cloud / cloud-first / cloud-ci-merge / check-exit-code / check-numpy-preload / ui-edit-check-smoke / same-seed-check-scope / no-golden-rerecord-on-branches / one-godot-local / no-kill-godot-by-name / no-popup-windows。数值对照方法在 [balance.md](balance.md)，审片在 [review.md](review.md)。

## 1. 谁跑什么

| 谁 | 跑 | 不跑 |
|---|---|---|
| 工作会话（自己的工作树） | `python tools/check.py --auto --jobs 3`（= `--changed`，按改动选项）+ 自己改动的回归项 `--only <名>` | 全量快检、金样重录、平衡批跑 |
| 协调人（合入时） | 推 `ci/<sha>` → 云端重录金样 + 真全量 → main 快进 | 不逐个分支再跑全量 |
| 云端（Claude 例行任务或 GCP） | 平衡批跑、配对对照、测试台、全量快检 | 截图、帧时 |

来源：36 §1.1（用户 10-14「测试流程里有好多重复跑的」）；记忆 cloud-ci-merge（10-25）、cloud-first（10-29）。

## 2. 规则

- **提交前快检必须过**；报错（`SCRIPT ERROR`、`Parse Error`、脚本加载失败）一律算失败；不为过检改检查本身（36 §2）。
- 快检输出写进文件看退出码，别 `| tail` 接 `&&`；先 `import numpy` 再 runpy 跑，防偶发循环导入崩（记忆）。
- 改 `screens/*.gd` 至少跑 `card_desc` / `touch_layout` 冒烟（10-30 漏跑导致整批起不来）。
- **同种子 TRACE 对照**：只在改局内代码且声称「只改画面」时跑 1 局；纯美术 / 文档 / 局外界面不跑（用户 10-12）；基线用 `build/trace_cache/`。
- **比同一局，看每秒状态行和局终汇总，别拿原始文件逐字比**：汇总里 `bot.peak`、`bot.peak_min` 的特效、飘字两项跟着真实时间走，同一份代码跑两次，约六成的分钟对不上，最多差 17 个；敌人和弹那三项不会变。`theme_parity.py` 和快检已经去掉它们（12-31 量的）。
- **「画面不变」的提速改动逐像素比**：`tools/probes/px_ab.py all` / `ult`（同种子各录一遍旧代码和新代码，docs/449 §2）：改之前先用 `tools/probes/game_snap.py` 存一份 `game/`，比的时候给 `--oldgame=<那一份>`。旧画法不留在代码里。
- **自己写小场景比画面，先拿旧代码和自己比一遍**：不是 0 差异就先找原因，不然新旧之间真有差别也看不出来（12-30 招式演示的对照就差点这样放过去）。画面读的真实时钟要固定住：每帧给 `core/wall.gd` 的 `frame` 加一，再带 `--fixed-fps`、`--clutterdbg=noparts`、`--bal=fx/grains=0`。旧代码要是从 git 导出来的，先让 Godot 导入一次：外文译文是导入时才编出来的，没有就显示中文，报的全是假差异。
- **顿帧、慢放、精英化定格只在玩家局走**，批跑和快检的自动对局里都没有。改这几样，或者删它们周围的开关，要另外比：整局加 `--realtime --playclock --fixed-fps 30 --perf --sfxstat --sfxlog`，无界面也能跑，新旧比 PERF 里的 `hitstop` 和每一行 SFXLOG（音高 0.82 的 `kill` 和 1.1 的 `kill_big` 那一对先滤掉，它按真实时钟凑数，旧代码自己跑两遍也不同）；连携、终结技再开画面逐帧比。12-30 误删了「连携不停顿」，27 局同局对照和全量快检都没报（docs/465 §4 第二步）。
- **删界面、删画法时，还有两样截图和同局都看不出来**：点击区（各界面对象里登记的矩形），和图什么时候读。旧代码常顺手先读好后面还要用的图，删了就变成用到那一刻才读，玩的时候会顿一下。12-30 删旧结算页时带掉过一处（docs/465 §4 第二步）。
- 不开 Godot 的小检查 `--auto` 都跑：`arch`（代码结构：接错名字、敌人字段没登记、大文件变多……，规矩和用法在 [code.md](code.md) §8）、`node_cue_lint`（特效写进了转平面后不画的列表）、`fx_dispatch`（特效分发链某个干员分支漏 `return`）、`sfx_names`（播了不存在的音名）——后三类错都没有报错，只会少画面 / 没声音（docs/449）。
- **内存漏只有 `python tools/leak_check.py` 看得出**：开着画面连打三局，约 1 分钟；动了对象谁存谁的改动跑一次，发版时 `ship.py` 也会跑（36 §7.8）。
- **转平面后的漏画只有 `plane_gaps` 看得出**：别的快检都是无界面局，转平面关着、旧画法照画。给干员加退场、触发、节点画面时，在 `plane_gaps_test.gd` 里加一条「当成开着跑，这一下确实画了」（docs/449 §10.2）。
- 小手感改动（单个怪移速这类）不专门开配对，随下一轮批跑带上（用户 10-21）。
- 角色分支上金样过期就忽略，不在分支上重录（10-22）。
- 已知红登记在 `tools/known_red.json`（owner / reason / due，≤ 14 天）。
- 给绘制 / 逻辑代码加 `g.prof_on` / `g.prof_add` 这类新的 `g.` 字段（如 `--prof` 分段计时）时，同步补测试里的假 Game 桩（如 `game/tests/boss_atlas_lifetime.gd` 的 `Run`），否则 `render_lifetime` 等契约测试报脚本错（协调人 12-01；ci/a5f52c07a 唯一红项）。

## 3. 本机规矩

- 测试全部静音（`--audio-driver Dummy`）、无窗口（`--headless`）；必须带窗口的经 `tools/godot_runner.py` 放副屏 / 屏幕外；测试不写玩家存档。
- 每会话 ≤ 2 个测试 Godot 实例（用户 11-11）；全机合计 ≤ `GODOT_MAX_PROCS`。
- **只按自己的 PID 结束 Godot，不按进程名杀**；后台驱动用停止标记文件 + 唯一标签（TaskStop 停不干净子进程）。
- 本机只跑：给用户看的录像 / 截图、安静机器帧时、编辑器 / Spine 渲染（用户 10-29）。

## 4. 机器人与测试台

- 机器人档位见 29；`--bot=human` 按用户真人习惯校准（308）。Boss 主轴机器人必须会，否则批跑无效。
- Boss 单场测试台 `tools/boss_bench.py`（177）：用时、破绽输出占比、Boss 来源占比、Boss 弹均值 / 峰值、空窗分布。
- 模块化快检、文本数字对账、图校验：204。

## 5. 交付前自查

- [ ] `check.py --auto` rc 0（读文件确认）
- [ ] 自己改动的回归项跑过；改界面跑了界面冒烟
- [ ] 该跑同种子对照的跑了，不该跑的没跑
- [ ] 本机没留自己起的 Godot / 驱动进程
