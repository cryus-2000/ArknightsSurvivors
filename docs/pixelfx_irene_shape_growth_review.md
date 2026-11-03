# 艾丽妮：形状与成长静态修订

状态：**未批准，approved=false**。审核依据为 `Claude outputs/pixelfx_remaining_review_1103/claude_review.md`（含第三节）及规范§11。没有帧条导出或运行时改动。

![自绘轮廓](../tools/pixelfx_fx/ref/irene_shape_proof.png)
![成长关键姿](../tools/pixelfx_fx/ref/irene_growth_proof.png)
![修订前后](../tools/pixelfx_fx/ref/irene_revision_compare.png)

## 原作参照与本次修订

已实际查看主目录 `build/ark_ref/irene/contact.png`、`index.md`、自有 `irene_hit.png` / `irene_02.png`，以及 `build/prts_ref/_raw/irene` 的meta、atlas与角色图。index的技能归属根据prefab推断，并非游戏逻辑证明；`irene_hit`在index带皮肤归属，使用其细长透镜语言是本轮审核第三节明确要求，不据此反称基础技能的全部原作效果。

观察到 irene_hit 为细长透镜闪光，irene_02 为十字遮罩；刺击及手炮命中已改为自行绘制的细透镜。原正八边徽记已移除，改为不规则断边十字，不再加原作未证明的剑徽/提灯符号。atlas的F_Sword、F_Weapon只用作剑与武器部件参照，不能由部件名称推出原作存在八边剑灯徽记。新月与上挑继续标注为本作设计。S3判定圆边缘改成noise式值噪声内缩与长短不一的断口，主体不越过r160。

本机 `_colors/irene.png` 缺失；按§11.13回退ark_ref。当前仅提出 `palette_src=build/ark_ref/irene/irene_hit.png`（该图有透明区/色带，不可直接把预览底色当技能色）；正式7阶由共享house.js统一提取并审阅，本分支不写第二份色阶。

**所有mask均为代码中人工绘制的点、线与多边形，不从原作或旧帧条复制、裁取、直接二值化。** 原作和原始Spine不进入git/包；manifest只记录来源路径和哈希。旧稿的旧FX截形已全部替换。

## 当前几何与覆盖

| 招式组 | 自绘mask | 实际来源与注意项 |
|---|---|---|
| 普攻 | attack_thrust | JSON blocks.attack len/w/y；base.len153、width26、y=-12。seg_irene._h3_thrust用seg_rect_along；长度乘op_range，宽度独立w_mults，不能把窄直刺改成扇形。 |
| S1与E1上挑 | s1_lift | S1 blocks.skills[0].attack_patch.on_first为首敌浮空1s；E1 attack.stages[0].on_first为第二段首敌浮空0.4s、每2s一次。相同视觉配方不能合并触发条件。 |
| S2 | s2_cleave | blocks.skills[1].do[0]半径attack×s2_reach=153×1.3，half=s2_half0.8。二度裂潮重新瞄准；第三次路线自身r150，非等距贴图复制。 |
| S3 | s3_wave、s3_cannon、s3_muzzle | S3起手r160/half3.2；随后12次手炮，局部cannon_r40。完整判定边缘中的断口是视觉设计；实际圆判定不挖空。命中透镜、枪口及目标短连线保核心，内部填充/碎光归deco。 |
| E2收尾 | 复用s2_cleave/s3_cannon的配方 | attack.finisher每3次，r=tide_r150、half=tide_half0.785、mult1.2、浮空0.8s；0.15s后追击2名。有再审时替换最后一段。不是docs91早期正文×1.4/3炮。 |
| 终结技E2 | ult_crest、ult_chain、ult_cut | ult_moves_c._irv_start/step/shuttle/final_cut；bal:ult/ir_verdict_r当前缺失，GD缺省550。旧备用ir_r708不能混用。断边十字、非等距张紧链线、贯穿斩分别覆盖定罪/锁定/行刑收尾；不是原作终结技认证。 |

全部mask裁到非空bbox；同名JSON记录source_canvas/source_origin/crop_offset/crop_box，`origin=source_origin−crop_offset`。原点落在裁后画布外是合法的；不为容纳原点保留白边。proof蓝十字只在可见范围绘制，原点数值始终列出。所有512²草稿白边已去除。

## 成长关键姿

E0同轮两段窄直刺（再审可加第三段）；E1第二段命中首敌才上挑，体现挑刺而非只增光；E2每第三次刺击最后一段变新月锥斩、浮空后手炮追击，保留真实节奏。S2从E1、S3从E2解锁；proof不假装E0可施放未解锁技能。所有机制来自当前JSON，图中人物和敌人仅是机制标记，不是角色动作素材。

## 代表E2技能试制计划：S2「裂潮」

先做一次前向新月斩的主命中帧，按上列真实扇角和半径，细透镜命中语言参照ark_ref，弧面为本作自绘。核心三范围档153×1.3×[1,1.25,1.5]，由共享整数格缩放接口定位；deco仅余光/甩出物。以后有二度/三度节点时按实际事件各播，不把三次叠同一帧。等待反预乘更新→一个E2技能导出→pixelfx_check→新旧静态对照→用户通过；现在不制作其余帧条。

准备片段（仅文档，不是targets修改；fx源码标识待试制时确定）：

```json
{"judge":{"op":"irene","opts":{"baked_radius":"len*s2_reach","span":"2*s2_half","origin_y":-10},"src":"game/data/characters/irene.json /blocks/skills/1/do/0 与 /base/len,s2_reach,s2_half；origin_off[0,-10]直接来自该条目"},"palette_src":"build/ark_ref/irene/irene_hit.png","check_sy":1.0,"ref":"tools/pixelfx_fx/ref/irene_s2_cleave.png","layers":true,"move":"skill"}
```

## 复现与验证

运行 `D:/Anaconda/python.exe tools/pixelfx_fx/ref/irene_build_review.py`。共9张1位黑内白外自绘mask与同名origin JSON，manifest包含引用来源、源码/数据哈希和proof哈希；approved始终false。builder只生成本人ref，不启动Godot或导出动画。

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
