# 推进之王：静态轮廓与成长审阅

状态：**待协调人审阅，approved=false**。本批只有轮廓、关键姿示意和来源记录；没有动画、运行时接入或最终游戏素材。工作树起点 `a1decf0ea`。

![轮廓审阅](../tools/pixelfx_fx/ref/siege_shape_proof.png)

![成长机制关键姿](../tools/pixelfx_fx/ref/siege_growth_proof.png)

## 来源与证据边界

以当前 `game/data/characters/siege.json`、`seg_siege.gd`、`ult_moves_c.gd` 和 `balance.json` 为准；docs/91 §11及后续修订解释精一「粉碎」、精二「破阵」的机制来源。本批不改数值、触发条件或角色动作。

碎石、地裂瓦片、岩刺和终结技分叉取本仓库既有 FX 的单个代表帧，文件、帧号和SHA-256写在图片同名JSON。锤面与扇弧、号令、落地形状为本作设计草图。**未取得并核验PRTS技能外形/原作Spine，不把本作旧素材当原作认证。** 需要协调人确认草图或提供原作轮廓后再继续。

mask为1位黑白，黑=内部、白=外部；同名JSON有origin与approved=false。蓝十字、机制箭头、敌人只在proof。旧素材截形保留原始单帧尺寸，alpha≥96并填内部棋盘孔；不是动画帧并集。原点为待审提案，不宣称最终运行时锚点已经对齐。

岩刺原始单帧32×56的脚底边界锚点为[16,56]。为使原点落在mask画布内，`siege_e2_spike.png`底部补1px白边成为32×57，保留[16,56]，不移动或缩放黑色轮廓；builder和同名JSON记录此例外。

## 招式组、判定来源和形状用途

| 组与mask | 当前判定来源 | 核心与装饰边界 |
|---|---|---|
| 普攻 `siege_attack_hammer` | JSON `/blocks/attack/{r,half,y}`：base.reach=92、half1.2rad、y=-10；`seg_siege._h4_hammer_release` | 锤头+前向弧核心。半径92×op_range；不能沿用GD fallback108，也不能把未被当前attack引用的base.reach_skill=108当有效值。火星/大光晕归装饰。 |
| S1 `siege_s1_command` | `/blocks/skills/0`：下一锤×1.5；sp_team；cmd_wave仅node:beast_king触发，base.cmd_r=180 | 基础S1用强化锤面和技力回复提示，**无该节点不画有伤害的号令波**。有节点时单道外扩边缘保留核心，内部填充和余辉归装饰。威令清状态是分支，不凭空增加攻击实体。 |
| S2 `siege_s2_slam` | `/blocks/skills/1/do/0`：leap_slam、base.s2_r=110，`_h4_slam`当前半径乘op_range | 落锤主形、判定边缘和裂地核心；扬尘/石屑/光晕装饰。不恢复用户已删除的火圈（docs/91后续审阅）。再跃在另一个真实落点再画，不等距并排。再跃·裂地另由base.leap3_r=140取值。 |
| S3 `siege_s3_heavy` | `/blocks/attack/heavy` + `/blocks/skills/2`：8s，锤击×1.8，interval1.33，50%眩晕0.8s | 是强化每一锤，不是另造全周攻击；判定仍用当前attack.r/half。静态锤面与普攻同外形是刻意保留判定；后续以厚度、重落姿和命中地裂表现重量，不能超出边缘。S3仅E2解锁。 |
| E1 `siege_e1_crush` | `/blocks/attack/crush`：r50×op_range、cap2；`_h4_hammer_after`只从本锤hits中的dead敌人取点 | 碎石有局部追加伤害，命中主形和局部边界归核心；细石屑、烟尘归装饰。不是全队任意击杀都触发。 |
| E2 `siege_e2_fissure` / `siege_e2_spike` | `/blocks/attack/breach`：len180、w30；spikes.step36、delay0.1、stagger0.012；`_h4_breach/_h4_breach_after` | 地裂主体和岩刺核心；颗粒、地面余辉装饰。判定长宽从当前数据取，瓦片宽64不是地裂长。静态图只交独立瓦片/岩刺，不画三根等距相同贴纸；后续既有机制步长不改，视觉避免重复轮廓。 |
| 终结技E2 `siege_ult_fracture` / `siege_ult_slam` | `ult_moves_c._sg_start/_sg_smash/_sg_step`，`Bal.v("ult/sg_r",540)`；leap路线再乘450/480 | 本作落点大锤与裂地终结技参考组；不使用旧版三道同心圈。builder读取当前GD默认与balance override，当前得到540；leap路线有效半径506.25。完整单道判定边缘与落锤轮廓另交ult_slam；分叉是内部局部纹理，不能单独代替范围。 |

终结技当前还有分拍地面震动、浮空后落地和路线号令波；这是一组本作设计，不伪称原作技能演出。其正式轮廓仍需协调人确认，当前分叉图是局部造型参考，未称完整终结技素材。

## E0 → E1 → E2 实际机制关键姿

| 档 | 关键姿与可见机制 | 装饰 / 定格 |
|---|---|---|
| E0 | 前向抡锤命中，给其他干员回复技力。基础S1强化下一锤并回复技力；S2/S3未解锁，不能为了展示在E0强行施放。 | 核心完整；余韵约0.25s、glow k≤0.25；仅队长普攻0.03s/技能0.05s。 |
| E1 | 本锤击倒的那个敌人处冒出碎石，一锤最多两处；命中回复技力翻倍。新增碎石关键姿与E0直接区分；解锁S2。 | 余韵约0.4s；同档核心不减；队长定格同E0。 |
| E2 | 每一锤从落点向前裂地，0.1s后出现沿线岩刺；精一碎石仍按击倒条件保留。解锁S3，碎颅击时仍保持前方判定。 | 余韵0.5–0.7s；全量装饰；白热首帧、第2帧降档、第3帧回中色；仅队长0.05/0.075s。 |

proof中的人物/敌方图形只是机制标记，未重画角色动作。每档核心完整、关装饰仍可辨施放者/方向/命中处；命中定格不受deco系数控制。队友无定格，同档核心与队长相同，只把装饰余韵减半；终结技仅E2。

## 后续门槛与复现

- 全档core+deco三档总预算≤900KiB，低档≤300KiB；本批静态素材体积不是最终帧条预算。
- 当前半径/基础半径在运行时缩放，线长/宽、圆范围、路线倍率分别遵从实际判定。最近邻、像素格对齐；不把所有尺寸一律等比伸缩。
- 协调人确认轮廓后才接refMask。正式target还需judge/ref与GD符号/行号，当前没有target或四禁图检测结论。
- 后续需验证层对齐、队友核心不变、低档采样、判定边缘、四禁图、同种子TRACE和实机录像；本批不声称这些已经完成。
- 复现：在本工作树运行 `D:/Anaconda/python.exe tools/pixelfx_fx/ref/siege_build_review.py`，仅生成本人ref PNG/JSON/proof/manifest，不启动Godot。
- `siege_shape_manifest.json` 记录源文件哈希、当前base快照、mask及proof哈希；审批始终false，由协调人另行确认。
