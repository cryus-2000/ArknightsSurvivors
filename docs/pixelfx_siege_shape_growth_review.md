# 推进之王：形状与成长静态修订

状态：**未批准，approved=false**。依据 `Claude outputs/pixelfx_remaining_review_1103/claude_review.md`（含第三节）和规范§11修订。没有帧条导出、game或targets改动。

![自绘轮廓](../tools/pixelfx_fx/ref/siege_shape_proof.png)
![成长关键姿](../tools/pixelfx_fx/ref/siege_growth_proof.png)
![修订前后](../tools/pixelfx_fx/ref/siege_revision_compare.png)

## 原作参照与修订

已实际查看主目录 `build/ark_ref/siege/contact.png`、`index.md`、自有 `dilie_06.png` / `chuizi_01.png`，以及 `build/prts_ref/_raw/siege` 的meta、atlas、角色图；色阶参照 `build/prts_ref/_colors/siege.png`。index将dilie_06、chuizi_01归于S3 prefab，终结技借其视觉语言是本作设计，不反称原作终结技。

终结技地裂从粗实块改为细主线、多处分叉，向dilie_06的纤细破裂方向靠；S3增加不等长的齿边锤头提示，参照chuizi_01，而不是另造火焰武器。S1号令、S2和终结技落点边缘全部改为值噪声起伏、不同长度断口；变化向判定内缩，不用完美椭圆细线。S2不恢复用户删掉的火圈。

**全部mask由人工编排的点线/多边形绘制，不裁取、不复制、不直接二值化任何原作或旧帧条。** 参考图片不进git/包，manifest只存路径和哈希。旧FX直接截形全部替换。色阶源只声明 `_colors/siege.png`；该图标有金棕头发、暗红饰件和灰色锤头，正式7阶由共享house.js提取非肤色/非灰主色后审阅，不在本分支另抄一套。

## 几何来源与覆盖

| 招式组 | mask | 当前来源 |
|---|---|---|
| 普攻 | attack_hammer | blocks.attack.r=base.reach92、half1.2、y=-10；seg_siege._h4_hammer_release半径乘op_range。不能误用未被当前attack引用的reach_skill108或GD默认108。 |
| S1 | s1_command | 强化下一锤×1.5并回复技力；仅node:beast_king才有r=cmd_r180号令波。无节点不画假伤害区。 |
| S2 | s2_slam | blocks.skills[1].do[0] leap_slam，s2_r110×op_range；再跃另落点；再跃·裂地另读leap3_r140。圆边缘向内noise破口、锤面/主裂核心，尘土装饰。 |
| S3 | s3_heavy | attack.heavy与skills[2]：8s，伤害×1.8，interval1.33，50%眩晕0.8s；仍为前方锤击判定，齿边锤剪影不能扩成新AOE。 |
| E1 | e1_crush | attack.crush：r50×op_range、cap2；_h4_hammer_after只取本锤hits中dead敌人。碎石命中主形是核心，细屑和尘是装饰，不改全队击杀触发。 |
| E2 | e2_fissure/e2_spike | attack.breach len180、w30；spikes step36/delay0.1/stagger0.012。地裂主体/岩刺核心；既有机制步长不改，视觉避免等距相同贴纸。 |
| 终结技E2 | ult_fracture/ult_slam | ult_moves_c._sg_start/_sg_smash/_sg_step；bal:ult/sg_r未覆盖，GD缺省540；leap路线再×450/480=506.25。细分叉与单道断边共同表现实心圆伤害，不把分叉线误称只有线伤害。 |

全部mask按非空bbox非对称裁紧，包括原1128²终结技画布。source_canvas/source_origin/crop_offset/crop_box写同名JSON，裁后origin=source_origin−crop_offset，允许画外原点；不为原点补白边，岩刺旧32×57补边方案作废。mask是待审设计，尚未声明运行时锚点已验证。

终结技大范围边缘即使裁紧仍很宽，因此仅作静态构图参考，不能把整张直接做成长帧条。正式试制应由共享接口处理范围边缘或拆局部帧条，在48/12MB显存门禁内审阅；当前不声称显存预算已验收。

## 成长关键姿

E0抡锤命中并给其他干员回复技力；E1本锤击倒的敌人处碎石（每锤最多2处）、技力回复翻倍，解锁S2；E2落锤后向前地裂，0.1s后沿线岩刺，精一碎石按原条件保留，并解锁S3。来源为当前JSON与docs91§11后续修订。proof图中标记只是机制关键姿，不替换角色本体动作。

## 代表E2技能试制计划：S2「跃空锤」

先做一个落地事件的锤面＋细分叉主命中帧；参照dilie_06但自行绘制。核心半径三档110×[1,1.25,1.5]，单道范围边缘按整数格定位；内部裂纹与主锤核心，尘屑/光晕deco。不得画火圈，不改跃起动作或落点。待反预乘合入后仅做此E2技能，提交pixelfx_check与新旧静态关键帧对照，用户通过后再做其余招式/E0/E1；现在仅交计划。

准备片段（只在本文，未修改targets）：

```json
{"judge":{"op":"siege","opts":{"baked_radius":"s2_r","span":"2*pi"},"src":"game/data/characters/siege.json /blocks/skills/1/do/0/r -> /base/s2_r；seg_siege._h4_slam乘op_range"},"palette_src":"build/prts_ref/_colors/siege.png","check_sy":0.55,"ref":"tools/pixelfx_fx/ref/siege_s2_slam.png","layers":true,"move":"skill"}
```

终结技后续target单独用 `bal:ult/sg_r`，不把上面S2半径用于终结技；GD路线倍率需写符号和当前行号。

## 复现与验证

运行 `D:/Anaconda/python.exe tools/pixelfx_fx/ref/siege_build_review.py`。共9张1位自绘mask、origin JSON、来源/输出哈希与两张中文proof。approved始终false。本批不跑Godot、TRACE、录像，不导出帧条。

## §11 定稿接口与交付边界

以 `1418c62bc:docs/242_pixelfx_unleashed_spec.md` §11 为准，取代旧稿的连续缩放、每人低档300KB、三档队友版及透明补尾做法。

- 核心范围出基础、+25%、+50%三档，就近挑档后走 `vfx.int_scale` 吸附整数格；与判定允许差±1格（2世界像素）。只让装饰连续缩放，不把玩法范围取整。长度、宽度、扇角与半径分别遵从真实判定。
- 桌面每人 core+deco、E0–E2合计≤900KB；显存全档≤48MB、低档≤12MB。网页全队总计≤4MiB，不再分配每人300KB；只出E2，普攻不出deco_lo，低档≤12帧、画布≤192px。
- E2出core+deco、第二种子和_tm；E0/E1各一个种子的core+deco，不出_tm。E0/E1队友回退E2_tm，网页E0/E1回退E2。队友不降透明度、不乘额外队友系数，只靠E2_tm的装饰余韵短；不补透明尾帧。
- 统一使用五参 `vfx.px_ul_tex(base, variant, teammate, layer, elite)`，不写本地桩。完整回退为去变体→去_tm→降档e2/e1/e0→无档位后缀；装饰到底仍缺失则不画。
- 光晕只在_deco，以反预乘后的直通alpha存储；不出_glow。**等待共享反预乘导出更新，在明确放行前不导出任何帧条。** 两层共享实际裁切布局与原点，不保留大片透明画布。
- 核心主体、首帧白热芯与实际范围边缘完整保留；大光晕、甩出物、范围内部填充与余韵归装饰。装饰关掉仍能认施放者、方向和命中处。首帧白热、第2帧降档、第3帧回中色；禁规整放射、多重同心圈、等距重复。
- E0余韵约0.25s/glow≤0.25；E1约0.4s；E2约0.5–0.7s。命中定格仅队长，E0/E1普攻0.03s、技能0.05s；E2为0.05/0.075s，独立于装饰，走o.impact_pause总闸，不改1.5s真实时间/0.28s模拟时间限频。
- 个人终结技只处理招式本体；公共蓄力、切入、粒子、冲击帧、震屏与顿帧由ult.gd统管。终结技仅E2。公共暴击/弱点/破绽不烤入个人mask。
- 每人先一个E2技能，用共享 `pixelfx_compare_sheet.py` 交新旧静态关键帧对照，用户通过后才做其余招式与E0/E1。Codex交分支、帧条、图案检查与对照图；TRACE和录像由统一批量流程执行，个人不自行跑。
- 本批只有静态自绘mask、中文proof与计划，不宣称动画图案检查、包体/显存最终预算或实机验收通过，不提交原作图片、不修改game/targets/exporter。
