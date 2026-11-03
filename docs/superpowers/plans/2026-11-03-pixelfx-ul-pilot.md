# pixelfx 首批两人实施计划

> 使用 subagent-driven-development 执行，逐人规格审查及代码审查。

**Goal:** 按用户要求执行 codex_brief_pixelfx_unleashed_1103，先完成水月和艾雅法拉可供视觉验收的候选。

**Architecture:** 每人从 claude/pixelfx-unleashed-skadi（6a3a4b24d）开独立 codex/pixelfx-ul-<id> 分支。沿用现有 pixelfx 导出和 fx/px_unleashed 开关，只改本人的视觉调用，不改判定、数值、角色动作或共享 ob_core/vfx。

**Tech Stack:** pixelfx JavaScript、Python/Pillow 导出、Godot GDScript。

## Chunk 1: 水月
- [ ] 核对 seg_mizuki.gd 与 ult_moves_b.gd 水月段所有普攻/技能/终结技视觉入口，保留玩法语句与调用顺序。
- [ ] 在 tools/pixelfx_fx 下制作 ak-mizuki-ul-*：蓝紫伞击的偏心扫掠、弯曲触手穿刺与终结技爆发；不是同心水环。保持现有设定色。
- [ ] targets_mizuki_ul.json 导出队长双变体、队友短余韵；全档 PNG 总计不超过 550 KiB。按用户新提供的 pixelfx_web_lo_rule_1103.md 从第一种子全档PNG最近时间抽样15fps，生成同画布/原点的_lo，低档≤150KiB。各人seg暂用本地px_ul_tex取名函数，web或fx/px_ul_lo=1选_lo，终结技同样覆盖。
- [ ] 按 pixelfx 技能渲染查看、至少三轮修正，检查边界、末帧、尺寸、时长、体积。
- [ ] 接入 seg_mizuki.gd 与 ult_moves_b.gd 本人段；art.gd 一行登记；index.json 仅本地生成。不动共享 ob_core/vfx。

## Chunk 2: 艾雅法拉
- [ ] 独立分支同样核对 seg_eyjafjalla.gd 与终结技本人段；以岩浆弹体、爆燃、火山喷发形成力度，保持现有火焰设定色。
- [ ] 制作 ak-eyjafjalla-ul-*、targets_eyjafjalla_ul.json，执行同样的双档、变体、队友、体积和三轮视觉检查。
- [ ] 开关接入仅本人视觉路径，保留全部弹道运动、伤害与状态逻辑。

## Chunk 3: 验证与交付
- [ ] 短本地静态/解析 sanity；所有 Godot 经 godot_runner.py，静音，无窗口，录像必要窗口除外。
- [ ] 提交明确选择的任务文件，报告提交号；按 cloud-first 请协调人推分支后完成 check.py --auto --jobs 3、seed13 后期560秒与 maxprog 终结技 TRACE 开关对比。未取得结果不得声称一致。
- [ ] 只录新版：展示段按普攻、S1、S2、S3、终结技、队友版顺序各2–3次，正常地图少量怪；实战段后期满编30–60秒。realtime、30fps、原色原速、单段≤25MiB，输出到 Claude outputs/pixelfx_unleashed_<id>/。旧版仅内部目视比较，不录旧版或左右对照。
- [ ] 追加fx/px_ul_lo=1低档完整展示段，检查抽帧后动作及选用无误。
- [ ] 审查开关关闭回退、无玩法 RNG 改动、队友不定格、低档可选用、文件范围与预算。
- [ ] 提交 handoff，清楚区分素材完成、接入完成、云端验证与用户视觉认可；其余八人等待首批认可。

## 当前接口缺口
### 最新形状与成长补充（优先于上文旧预算和统一全量外观）

- `pixelfx_shape_rule_1103.md`：先提交轮廓/草图确认，再将动画限制在批准的 mask 内；判定参数读取实际 JSON / GD / balance 覆盖，不把 GD 默认值当最终值。用户补充：PRTS 缺少原作特效不阻塞制作，缺失部分按本作设计画草图并如实标注来源。
- `pixelfx_growth_rule_1103.md`：普攻/技能分 E0、E1、E2，核心保留本档完整判定；E0装饰约0.25s、glow≤0.25，E1约0.4s，E2约0.5–0.7s。E1有机制对应的新增视觉元素，E2有机制对应的形态质变，不能只加亮。
- 水月 E1 对应拖拽、E2 对应深蓝之籽离身游猎；艾雅 E1 对应熔蚀、E2 对应低抛三连与熔池。依据 docs/91 的方向，但实际机制和范围以当前运行时代码及数据为准。
- 命中定格仅队长：E0/E1 普攻0.03s、技能0.05s；E2 普攻0.05s、技能0.075s；不乘 `fx/px_deco_k`。终结技始终E2强度、不另做三档。
- 命名 `fx_<人>_ul_<招式>_e0|e1|e2[2][_tm][_deco][_lo]`；调用传真实 `o.elite`，缺档回退最近的较低档。队友只减本档装饰余韵，核心不缩、不降透明度；低档保留三档的两层。
- 全档预算更新为每人900KB、低档300KB，包含全部三档。E0/E1优先单种子。范围成长使用当前判定半径/烤制基础半径同比例缩放两层，最近邻保持清晰，不新增玩法判定。
- 录像改为每招 E0→E1→E2→E2+范围成长，再补核心单独显示与队友/低档。尚未解锁的技能只能明确标作强制样式演示，不能宣称正常E0即可释放。保留终结技、后期满编段。
- 当前已完成层对齐/抽帧检查的素材是前一版候选，不代表形状约束或成长分档已完成；录制已停止，先交合并后的形状与成长审查包。

用户追加 `Claude outputs/pixelfx_layer_rule_1103.md`，现已替代烤入光晕的单层方案。两名均需重新导出 core/deco：同画布、原点、帧数、fps；队友核心完整保留，只缩装饰余韵；低档两层均从全档抽帧。接入 `fx/px_deco_k` 默认1，装饰先画、核心后画，实时motes/震动也归装饰。每招展示2次完整+1次装饰为0；全档预算按两层合计。之前单层录像仅为过时制作记录，不计最终验收。

低档契约已由用户提供 Claude outputs/pixelfx_web_lo_rule_1103.md，按该文件执行；网页包排除全档和公共vfx取名函数由协调人统一集成，本分支仅本地取名兼容。用户已明确名单按归溟幽灵鲨 specter_unchained，非浊心斯卡蒂，不套用设定红条款。

硬检查：首帧白热、次帧降档、第三帧中色；实时motes普攻8/技能14；队长pause 0.05/0.075秒，队友无定格；tm只缩余韵不降透明度；高频双种子、全向随机转角；导入fix_alpha_border=false。
