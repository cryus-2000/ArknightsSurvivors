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
- **「画面不变」的提速改动逐像素比**：`tools/probes/px_ab.py all` / `ult`（同种子各录一遍旧画法和新画法，docs/449 §2）；旧画法留一个 `game.OPT_*` 开关给它切。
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
