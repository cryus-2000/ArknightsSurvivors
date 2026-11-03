# 水月形状＋精英化关键姿势审阅（11-03）

本轮仅新增静态提案与证据说明，未修改游戏行为、动画JS、targets或运行时接入；未提交。六招式形状提案和新增三档关键姿势均待协调人／用户批准。原作FX没有现成PRTS参照不阻塞本作设计：缺的部分已明确标为本作草图，不能伪称原作。

**先看组合图：`mizuki_shape_growth_review_proof.png`**。上半是六组轮廓与真实atlas部件；下半是E0伞击追击、E1拖拽卷钩朝水月收回、E2水母离身游猎。箭头只解释真实方向，不进入动画mask。三张keypose各640×256、1bit、origin=[120,128]；都是本作机制关键姿势草图，不是原作技能帧。

## 当前机制依据（覆盖旧文档）

- `docs/91_elite_forms.md:40`、§9（:304起）规定E1拖拽、E2深蓝之籽离身游猎。该节仍写旧三方向S3／固着和拖拽40，不能作为当前参数；当前JSON+seg优先。
- E0：完整伞击和目标触手追击；没有E1拖拽、没有E2离身水母。S1可用，S2/S3按现有解锁规则，不制作“精零施放未解锁S3”的假验收画面。
- E1：`mizuki.json /blocks/attack/tentacle/pull`（:705–711），cond `elite>=1`，dist `$drag_dist`；`/base/drag_dist` :304 当前 **20**。`seg_mizuki.gd:_h3_tentacle` :282–291 在目标未死时调用 `_e3_pull`；`_e3_pull` :704–711 只有 `displace_one` 成功才发卷触手图。因此卷钩应与真实拉近同步，不能对Boss或没拉动的目标假拉。
- 实际拖拽并不固定20世界像素：`seg_angelina.gd:39–72 displace_one` 乘局部force、灯内force_lit、elite_mult=.5、kb_taken、重型=.3和enemy_kb_mult，并截断不穿过中心；最终走已有apply_kb。提案箭头是向水月的方向示意，不能新增位置改写。
- E2：`mizuki.json /blocks/attack/jelly` :738–754，cond `elite>=2`；范围200×op_range，every1.2、S3时every×.5，speed420、back160、mult.4、stun.3。水母数取当前 `_h3_st(t_n)`，不是固定额外加3只，也不是S3额外追击数直接加到水母数。
- `seg_mizuki.gd:_e3_jelly_tick` :731起：home→out→back；home按`_e3_jelly_home` :715起漂浮，home冷却到0才选目标；out跟踪目标，目标死或超时转back，到达调用 `_e3_sting`；back以160回巢，到家才重设every。只读j.p/j.v/j.ph，不生成另一个投射物、不增加hit事件。
- `_e3_jelly_pick` :798起排除已被别只水母锁定的目标，优先最近3秒被触手标记的目标，其次最近。`_e3_sting` :815起按当前伞击基础/成长dmg/_dmg_bonus和满足条件dmg_mults，再×.4；不是S1充能攻击patch×3，也不是爆炸AOE。普通目标束缚.3、精英减半、Boss无束缚；命中仍可造成原有伤害。

## 三档具体视觉提案

| 档 | 保留的完整核心 | 机制关键姿势 | 装饰与定格 |
|---|---|---|---|
| E0 | 真实R和half驱动的伞弧、触手主体／接触点 | 单条清楚的刺入触手；不加卷钩拖拽，不加游猎水母 | 余韵约.25秒，glow k≤.25；仅队长普攻.03秒／技能.05秒 |
| E1 | E0核心不缩水；新增小卷钩是拉动机制的可读核心形态 | 接触→末端卷住→随实际目标位移朝水月收回。没有成功拉动就不播拉近姿势；不画新增伤害圈 | 余韵约.4秒；定格同E0；可关闭雾／光点但仍看见卷钩 |
| E2 | E1轮廓＋已有自主游猎水母本体／触须蜇刺核心 | home两侧漂浮→out顺j.v前伸伞盖、触须拖后→命中短触须甩落→back收伞回巢。不是把E1刀弧加大、也不是空闲水母当作质变 | 余韵.5–.7秒、完整白热光晕／motes；仅队长普攻.05秒／技能.075秒 |

队友每档的core与该档队长第一种子相同；仅本档deco余韵减半，透明度不降，帧数/画布补齐。定格独立于 `fx/px_deco_k`，队友不请求普通命中定格。E1卷钩和E2水母机制本体不能因为deco=0消失，雾、喷点、尾光可削。

## 六招式分档与命名计划（未实施）

- sweep：E0基础伞击，E1/E2伞击主判定相同，机制差异靠实际追击卷钩／水母游猎体现。
- awaken：E0/E1/E2的S1强化伞击，仍取真实R×patch倍率；命中冲击80半径单独来源，不能把整个强化伞击当80圆。
- bind：常规只展示E1/E2已解锁S2；拖拽只在真实成功事件表现。E0不存在的S2不为凑档造机制。
- mirage：常规只展示E2已解锁S3；整范围触手与范围边缘仍待形状批准。不能让E0就有同样的全场形态。
- tendril：E0刺入／E1卷钩回收／E2保留卷钩并配合真实jelly-sting。留场圆与单点触手不是同一种判定。
- bloom：施法/爆发用途按调用者elite分档，终结技用途始终传视觉elite=2；终结技不制作E0/E1视觉档，也不改变终结技解锁规则。

文件后缀 `fx_mizuki_ul_<move>_e0|e1|e2[2][_tm][_deco][_lo]`；E0/E1先单seed，E2第二seed按预算。最终helper由调用方传 `o.elite`，终结技传2；缺档只回退最近低档，不凭缺纹理偷偷显示高档。当前旧runtime helper没有elite参数，旧单层/分层素材没有实现本计划。

**新预算：三档全档合计≤900KB，低档≤300KB。取代此前550KiB/150KiB等旧阈值。** 当前旧候选36张342,640 bytes／12张95,870 bytes只是暂停的两层单档数，不代表三档已导出或已通过新预算验收。

## runtime接入应读取什么（未实施）

1. `character.gd:42 var elite:=0` 是真实干员阶段；`character.gd:930 advance`，:955–959 elite分支写 `elite=int(n.level)` 后调on_elite。水月 `data_operator.gd:4` 直接继承character，所以seg的o.elite就是该字段；条件编译入口 `ob_core.gd:236/252–253 cond_true` 也读o.elite。必须读取本人o，不读队长elite。
2. 伞击释放时直接复用 `_h3_umbrella` :154–176 已算出的R/half/ang。R由 `h3_umb_radius` :57–58＝数据r×成长area×`o.stat(op_range)`×满足条件的r_mults，再乘当次S1patch.r_mult；S3把half=PI。`character.gd:766 stat` 是属性接口，不能另抄范围加成公式。
3. `op_api.gd:320–321 arc_targets`→`enemies.gd:765–779 arc_hit` 真正命中检验含 **radius+e.r** 和 **half+.15rad**（仅非全圆）。因此名义150°实际允许敌人中心到167.19°；敌人尺寸和角度宽容不应被误称新AOE。当前静态sector mask画名义边缘，不是完整enemy-center判定包络；显示核心统一画数据定义的名义R/half边缘，敌人体积／角度宽容只作为碰撞容差记录，不另提视觉决策。本轮没有更改容差。
4. 烤制基准R0从JSON导出，metadata记清单位、canvas/origin；播放core/deco同乘 `Ractual/R0`，最近邻。必须计入op_api sprite已经使用的绝对scale，以及Ult.strip另乘PX的单位差，不能重复×PX。动态half改变时需要mask角裁剪/对应参数，不靠圆贴图旋转蒙混。
5. 留场触手 `_h3_stakes_tick` :327–330 使用sr和sr+e.r；S1延迟冲击 `_h3_run_delayed` :345–351使用dl.r+e.r，分别按真实中心/R缩放。E2的rr200×op_range是索敌范围，不能把飞行水母放大为半径200的攻击本体；水母本体按机制形态表现，若另画索敌边缘才同比例缩放。
6. 当前候选seg:196–201对所有elite使用E2命中定格，不符合新增规则；批准后改为读本人elite的03/05和05/075两档，仍在命中成功且队长分支，独立dk。禁止通过增伤、改频率、加命中事件来凑成长质变。

## 审阅入口与下一步

- 六招式证据与旧候选问题：`mizuki_shape_audit_1103.md`。
- 六张轮廓metadata：`mizuki_shape_proposals.json`；三档keyposes metadata：`mizuki_elite_keyposes.json`。
- 组合图已包含中文档位名、方向提示和规则摘要。原作缺失的FX用本作草图继续评审；等待的是轮廓/三档方案认可，不是等待找到不存在的PRTS文件。
- 认可后才接mask、生成三档core/deco/full/low、改视觉取名和定格参数，再重做录像及自动形状过滤。当前不运行新Godot/动画导出、不提交。
