# 艾雅法拉：判定几何审计与轮廓提案（待确认）

状态：按 `Claude outputs/pixelfx_shape_rule_1103.md` 停止新增动画与录制。以下只有审计、1位草图及元数据；没有修改运行时或 JS 动画，没有提交。五张主 PNG 是**本作设计的可见火焰/岩壳/熔缝轮廓**，不是 PRTS 技能演出描摹，也尚未获批。判定包络另存 *_envelope.png；它们不是建议显示在游戏里的白色实心圆。

## 原作证据边界

已读取 `tools/spine_run_trial/cfg/eyjafjalla.src.json` 指向的主仓库 `build/prts_ref/_raw/eyjafjalla/char_180_amgoat.35.json`、atlas 与 meta。meta 记录来源为 `https://static.prts.wiki/spine/`，资源 `char/char_180_amgoat/char_180_amgoat/char_180_amgoat`。原始动画包含 Attack、Skill_Start、Skill_Loop、Skill_End；70个 slot / attachment 均为角色、手杖、衣物、表情等，没有在此角色资源中确认独立弹体、爆点或喷泉技能VFX轮廓。角色攻击动作和手杖不是法术外形的证据。

按用户后续决定，缺失原作技能VFX**不阻塞**：五类效果统一清楚标为“本作设计”，不伪称已按原作轮廓。角色原作资源继续仅作角色身份/配色佐证；终结技、低抛三连与熔池是本作设计。

## 数据与实时判定：五类美术资源

表中 JSON pointer 均相对 `game/data/characters/eyjafjalla.json`。`S = o.stat(&"op_range")`，实际值受成长/藏品/当前状态影响，不能只烤基础值；JSON 中 `$key` 先解析为 `/base/key`。源码行号为当前候选，后续改动会漂移。

| 美术类 | 判定数据与代码出处 | 实际几何 / 动态值 |
|---|---|---|
| impact（普攻、S1、精二低抛、副弹、终结技预热/落点） | `/blocks/attack/aoe`、`aoe_mults`、`/blocks/skills/0/attack_patch/aoe_mult`；seg `hw_aoe` L31、`hw_shell_fire` L47、`_hw_cast` L110、`_hw5_lob_land` L1040附近；ult L1294/L1344 | 普攻爆点半径 `58*S*条件倍率乘积`；精一条件×1.25；站定0.6/1.6/2.6秒三个条件各×1.15（累计）。S1再×1.4，最多前三次攻击。S2另见ignite。低抛仍沿用实时aoe；三角点偏移 `/blocks/attack/lob/spacing / sqrt(3)`，基础40/sqrt(3)，不是爆炸半径。`tri_aoe=1.2` 当前只在base声明，未找到消费代码，不应擅自乘。火星副弹r30、熔岩团r40、熔岩天降r45来自相应on_explode/on_hit条目，seg L206按各自b.r保存，不统一假定吃S。终结技预热110、主落点120为ult硬编码。 |
| ignite（S2爆点、meteor2引燃） | `/blocks/skills/1/do/0/aoe`、`aoe_mults`、`aoe_mult`→`/base/s2_aoe`；`/base/ign_r`；seg L76–78、L213–263 | S2半径 `58*S*1.3*(1.25 if elite>=1 else 1)`，其aoe_mults没有普攻站定条件。meteor2先筛选落点r+敌人r内已燃目标，再每目标扩散半径ign_r=70，使用敌人中心距离；引燃爆点与传播范围不是同一个爆炸半径，不应共用一个任意缩放火团。 |
| bolt（普攻/S2/低抛/S3/终结技火山弹） | `/blocks/attack/look`、`/blocks/skills/1/do/0/look`、`/blocks/skills/2/pulse/projectile`；seg L110–119、`hw_lob_volley` L988；ult L1254–1257 | 直射弹本体碰撞r=`b.r(default8)*sz`，与爆炸aoe完全不同；直射速度280、S2速度320来自base。低抛轨迹使用 spacing/flight/apex，不是按可见火球大小判定。S3 projectile.radius=75供落点，不能当飞行弹头碰撞半径；S3飞行0.3–0.85、apex24；选点搜索半径 `(range+aim_pad)*S = 350*S`，seg L522，随后在选点x±50/y±40抖动，不能把搜索半径当落点伤害半径。终结技火山弹是视觉飞行到预定落点，实际命中由ult定时落点判定，不存在独立沿途火球命中。 |
| fountain（S3表现 / 自创终结技喷发） | `/blocks/skills/2/pulse/do/0/r`→`/base/s3_r`；ult `aim_r` L42、`_ey_start` L1211、`_ey_step` L1331–1334；`game/data/balance.json#/ult/ey_r` | S3每处圆半径75*S，由通用shape_radius计算，来源是目标落点，不是脚下装饰。终结技R=`Bal.v("ult/ey_r",590)`，当前balance覆盖为**526**，可由运行参数再次覆盖；中心火柱140与外侧热浪共同覆盖R，140不是整个终结技范围。判定分界 `er=R*(1-Bal.v("ult/edge_w",0.15))`。`ult.in_circle` L870按敌人中心距离≤r，没有额外敌人半径。 |
| pool（精二中心池、S3池、自创终结技熔岩区） | `/blocks/attack/lob/pool/0/r`→pool_r50；`/blocks/skills/2/pulse/do/1/r`与`r_mult`→75×0.8；seg `hw_pool` L333–365、`hw_draw_pools` L697；ob_core `shape_radius` L509–520；ult L1280、L1371 | 精二池半径50*S；S3池60*S；通用shape_radius先r*S再r_mult。终结技池 `Bal.v("ult/ey_lava_r",300)`，当前balance覆盖为**267**，不是300；动态参数仍可覆盖。池持续和伤害跳时来自JSON/ult段表，不从动画猜测。 |

普通直射与低抛爆点还涉及敌人自身半径（例如seg L1047 `<aoe+e.r`），终结技in_circle只按中心。轮廓应标称技能半径本身，不能把目标碰撞体半径烤进画面。

## 当前候选不符合新约束的地方

1. `ak-eyjafjalla-ul-impact.js` 的r8–30、团块宽10–20等为手写外形；`_ey_px_burst` L1166按 `clamp(radius/32,0.7,2.4)`缩放并上移20*sc。没有保证核心边缘正好等于判定半径，半径大时还被2.4上限截断。普通/S1/精二/终结技预热共用条不能保证几何一致。
2. ignite沿用相同程序火团，heavy只改局部宽度；未分别表达S2命中圈与meteor2传播半径，也不是经批准的原作轮廓。
3. bolt核心约12×11的噪声岩块，经 `PX*size*.75`缩放，与直射碰撞r8*sz未建立同源约束。终结技火球无沿途判定，须明确“装饰弹”身份。
4. fountain的火舌高度85–170、宽14–29为程序参数，终结技固定sc2，与R/140不同源。垂直喷柱是演出高度，不等价于地面圆；需要独立的地面边缘mask及自创喷柱草图批准，不能用喷柱宽度冒充526半径。
5. pool虽然用实时r/66缩放，但核心最长熔缝随机到26–66，不保证连续/清楚的r×1.0边缘；纵向×0.48使画面是椭圆，实际伤害为屏幕平面圆。现有脚下pulse提示也没有伤害判定，不能作为攻击范围提示使用。
6. 目标条目目前没有数据读取契约/硬编码来源字段，源码也未读取mask。新形状自动过滤（放射/同心/等距/持续白）尚无本任务可引用的通过结果；旧分层验证只验证帧数、像素、体积，不能冒充形状检查通过。

## 待确认的黑白草图

文件在 `tools/pixelfx_fx/ref/`：`eyjafjalla_{impact,ignite,bolt,fountain,pool}.png`，均为真实PNG 1位黑白，原画布与现有条一致；`eyjafjalla_shapes.json`记录画布、精确原点、参考半径、未批准状态及SHA256。`eyjafjalla_shape_review_proof.png`为单独审阅图，红十字标原点，文字明确UNAPPROVED；不会把标注烤进运行mask。

主PNG现在是具体的可见轮廓提案：impact横裂短焰口、ignite上卷重火舌、bolt断裂岩壳、fountain错落喷柱与底部裂口、pool非等角分叉熔缝。判定包络圆已改名为 `eyjafjalla_<move>_envelope.png`，仅作同源几何审计；审阅图红十字标原点。主PNG为1位黑白，已限制在对应包络内。包络参考半径56/56/8/72/50只是原画布归一化单位，实施时需要读取实时判定r与导出基础半径换算，不能把这些数字当玩法常量。

轮廓仍需协调人/用户确认后才能接入动画。原作FX缺失不是待解决前置条件；当前待确认的是这些明确标注“本作设计”的具体形状与下述成长区分。

## 三档成长与关键帧提案

审阅图 `tools/pixelfx_fx/ref/eyjafjalla_growth_keyposes.png`，元数据 `eyjafjalla_growth_review.json`。图为静态设计示意，没有实现动画或修改玩法；由 `tools/pixelfx_eyjafjalla_growth_review.py` 读取当前JSON生成。三列分别展示飞行、命中、命中后的可见机制，而非仅改亮度。

| 档位 | docs91与当前实现 | 拟显示的机制区别 | 装饰 / 定格 |
|---|---|---|---|
| E0 基础 | docs91 §3；JSON `/blocks/attack`；seg `_hw_cast` L110及 `hw_shell_fire` L47 | 单发直线岩壳弹与短焰口；若有复咏节点，E0按既有规则合并伤害，不擅画双发；没有熔蚀裂纹，也没有三角池 | 余韵约0.25s、glow≤0.25；队长普攻0.03s/技能0.05s定格 |
| E1 熔蚀 | JSON `/progression/2`、`/blocks/attack/on_explode/1/on_hit/0` 条件elite>=1；melt_v0.08、melt_dur4；seg `hw_status` L320–326 → seg_logos `hw_melt_mark` L1121、`hw_draw_melt` L1134 | 敌人脚下暗红分叉裂纹保持4秒，跟随目标、再命中刷新，显示法术易伤机制。它是状态信息，不能随着deco=0消失。复咏第二发只在拥有`twin_cast`节点且1≤elite<2时出现，不当精一必有。 | 余韵约0.4s；定格与E0相同。E1解锁S2；不画未解锁S3 |
| E2 低抛三连＋中心熔池 | docs91 §3与§22审定；JSON `/progression/5`、`/blocks/attack/lob`、`/base/lob_*`；seg `hw_lob_volley` L988–1004、`_hw5_lobs` L1007–1036 | 三颗岩壳弹沿低弧飞行，地面小影子随弹走；三角落点依序爆炸，第三颗落完才在三角中心留池。保留E1熔蚀。**不画落点预示圈**。质变是轨迹+三连+伤害残留，不是单纯更大光晕。 | 余韵0.5–0.7s；队长普攻0.05s/技能0.075s。S3解锁。终结技始终用E2全量，不分三档 |

实际精英等级来源：`character.gd` L956 `elite=int(n.level)`，表现调用传 `o.elite`；不能以是否队长、当前技能、画面尺寸猜档。JSON的elite>=1 / >=2条件应继续由原玩法执行，视觉只观察结果，不改变解锁或投射物数量。

当前JSON/GD优先于旧设计示例：docs91早稿飞行0.25秒，当前 `/base/lob_flight` 是**0.36秒**；顶点20；spacing40。实际三角落点 `R=spacing/sqrt(3)`，`to=P+(cos(a)*R,sin(a)*R*0.7)`，后两发乘1.4；第k发wait=0.12*k。低弧参考docs91做质变，不把旧0.25强行改回去。中心池r50*S，持续1.2、每0.4秒跳，三发完成后才创建。

范围跟随：`hw_aoe`和`shape_radius`当前实时值即唯一真值，导出读取对应JSON基础半径写targets；播放使用 `actual_r / baked_base_r`，core/deco同比例，最近邻采样、锚点按像素格对齐，不改变判定r。不能为整数显示尺寸而把玩法半径取整。普通/S1/S2的elite、站定、技能补丁条件已列上表；E2“广/范围藏品”示例使用当前S与同一套公式，不能固定放大1.25冒充所有范围成长。

E1状态裂纹是另一类机制提示，半径源为目标e.r及当前 `hw_draw_melt` 贴图缩放，并不是aoe圈，不应随攻击范围藏品扩大到aoe尺寸。现有melt条透明度0.9与共享dim属于后续实现审计点，不在此次提案中改代码。

拟命名：`fx_eyjafjalla_ul_<move>_e0|e1|e2[2][_tm][_deco][_lo]`；取名函数增加elite参数，缺档向最近低档回退。E0/E1优先单种子；E2保留变体；每档tm核心与该档首种子队长core相同，仅本档deco余韵减半（E0约0.125s、E1约0.2s、E2约0.25–0.35s），透明帧补齐同长度。终结技固定请求E2。

命中定格不归装饰：仅队长、确实命中后按档调用；`fx/px_deco_k=0`仍保留。范围边缘与完整核心也不受该系数削暗；实时火星/震屏才受deco系数。共享world.dim及通用stage/windup装饰的协调项仍见主handoff。

当前候选尚未实现三档，旧214606/62634字节只是未分档历史候选，不代表新三档预算或完成状态。新预算为全档**900KB**、低档**300KB**（core+deco、全部三档合计）；超限先去掉E0/E1变体。后续验收顺序E0→E1→E2→E2+范围成长，每招式另看deco=0与tm；终结技仅E2。

确认前不接mask、不重建动画、不重新录制。确认后再实现同源数据抽取、动态范围传递、三档源选项、mask内部动画与自动图案检查。图案自动检查尚未运行，不能把旧像素/包体验证当作形状检查通过。
