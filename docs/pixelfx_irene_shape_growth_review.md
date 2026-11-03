# 艾丽妮：静态轮廓与成长审阅

状态：**待协调人审阅，approved=false**。本批只有轮廓、关键姿示意和来源记录；没有动画、运行时接入或最终游戏素材。工作树起点 `a1decf0ea`。

![轮廓审阅](../tools/pixelfx_fx/ref/irene_shape_proof.png)

![成长机制关键姿](../tools/pixelfx_fx/ref/irene_growth_proof.png)

## 来源与证据边界

当前 `game/data/characters/irene.json`、`seg_irene.gd`、`ult_moves_c.gd`、`balance.json` 为机制依据。docs/91 §5 提供成长方向，**早期正文中的锥斩×1.4、最多3炮已过时**；当前 JSON 为×1.2、追击2名，不能把旧段落当现值。docs/91 后文记录也已修订。

本批未取得并核验 PRTS 的技能轮廓或原作 Spine 演出，因此**不宣称原作轮廓已还原**。剑刺、上挑、新月、手炮及锁链取本仓库既有 FX 的单个代表帧，来源文件、帧号、SHA-256 在各图片同名 JSON 内。宣判徽记与贯穿斩是本作设计草图，不是新增的原作设定。需协调人决定是否认可这些本作参考，或补充原作参照后重画。

所有 mask 黑=内部、白=外部，PNG 为1位深；原点在同名 `.json`。蓝色原点十字、箭头和敌人标记只画在 proof，不污染 mask。现有素材截形保留原始单帧尺寸，取 alpha≥96 并填内部封闭棋盘孔；不是把多帧并成一张。原点目前为审阅提案，**不声称已验证最终运行时锚点**。

## 招式组、判定来源和形状用途

| 组与 mask | 当前来源 | 核心 / 装饰与接入约束 |
|---|---|---|
| 普攻 `irene_attack_thrust` | JSON `/blocks/attack/{len,w,y}` → `/base/{len,width}` = 153 / 26，y=-12；`seg_irene.h3_thrust_len/w`、`_h3_thrust` | 核心是窄直刺，判定为前伸矩形，不是扇形。当前长度乘 op_range；宽度另走 w_mults，**不能把宽度也无条件乘长度缩放**。光晕、碎光归装饰。 |
| S1 / E1 `irene_s1_lift` | `/blocks/skills/0/attack_patch/on_first`；`/blocks/attack/stages/0/on_first` | 同一个上挑视觉可复用，但S1首敌浮空1s；E1是第二段首敌0.4s且2s门控，两种触发不能合并。 |
| S2 `irene_s2_cleave` | `/blocks/skills/1/do/0`：半径 attack×s2_reach，半角s2_half；base = 153×1.3、0.8rad | 核心弧必须贴实际扇形边缘；旧素材截图仅定风格，不能直接把其像素轮廓当判定。二度裂潮重新瞄准；第三次路线另为自身r150，不是简单等距复制。 |
| S3起手 `irene_s3_wave` | `/blocks/skills/2/do/0`：r160、half3.2 | 全周起手浮空边缘完整；proof中央箭头表达上掀，属于静态设计提案。内部范围填充归装饰，禁止多道同心圈。S3仅E2解锁。 |
| S3 / E2炮击 `irene_s3_cannon` / `irene_s3_muzzle` | `/blocks/skills/2/do/1`：12发，cannon.r=40；普攻finisher.volley追击2名，延迟0.15s；`_h3_cannon`当前命中默认素材fx_cannon_burst | 命中爆点与枪口分开交。旧fx_irene_gun_burst是很小的枪口（代表帧60有效像素），不是大命中爆点；proof明确最近邻放大，mask原尺寸不改。枪口、到目标的短曳光、命中主形归核心；火星归装饰。12发逐次索敌，不画12个等距爆点。 |
| E2收尾锥斩复用 `irene_s2_cleave` | `/blocks/attack/finisher`：every3，r150，half0.785，mult1.2，lift0.8s | 共享视觉配方而非共享S2数值。存在再审节点时替换最后一段，保留两段/三段差异。 |
| 终结技 `irene_ult_crest` / `irene_ult_chain` / `irene_ult_cut` | `ult_moves_c._irv_start/_irv_step/_irv_shuttle/_irv_final_cut`；`Bal.v("ult/ir_verdict_r",550)` | 当前默认为绕身宣判，不是旧版前向扇形。balance缺ir_verdict_r，故实际用GD缺省550；balance.ir_r=708用于旧备用路径，不能混用。剑徽外缘、锁链命中、穿梭斩线、收尾主刃核心保留；尘墙、余辉、碎屑归装饰。三张分别覆盖定罪、锁定、行刑/收尾组。 |

终结技 `crest` 的195、`cut` 的210仅是静态审阅画布中的设计尺寸，不是游戏判定数字；正式导出应从 resolved judge 绑定550等当前值并按运行时范围缩放。锁链数和端点由实际目标决定，不按等距位置铺贴。

## E0 → E1 → E2 实际机制关键姿

| 档 | 可见机制与关键姿 | 装饰 / 定格 |
|---|---|---|
| E0 | 同轮窄直刺两段；再审节点可增加第三段。S1下一轮强化、首敌挑起。S2/S3尚未解锁，不能为展示假装E0可施放。 | 核心完整；余韵约0.25s，glow k≤0.25；仅队长普攻0.03s/技能0.05s。 |
| E1 | 第二段刺到首敌才出现上挑钩弧，配合被挑起的敌人关键姿；遵守0.4s/2s门控。解锁S2，不能靠全屏光圈冒充成长。 | 余韵约0.4s；核心不减；定格同E0。 |
| E2 | 每第三次刺击收尾由窄直刺变新月锥斩，敌人浮空，0.15s后手炮追击2名；另有普通刺击命中浮空/受控敌人的追诉路径。解锁S3。 | 余韵0.5–0.7s；完整装饰、白热仅首帧，第2帧降档，第3帧归中段；仅队长0.05/0.075s。 |

成长 proof 是机制关键姿，不是最终角色造型或动画。每个命中主体和实际范围边缘都归核心，不能通过 `px_deco_k=0` 取消；命中定格独立于装饰。队友无定格、核心与本档队长相同，只减装饰余韵；终结技只做E2。

## 下一阶段门槛与复现

- 每人最终全档 core+deco 三档总预算≤900KiB，低档≤300KiB；本批静态PNG体积不代替最终帧条预算。
- 当前范围 / 基础范围在播放时解析，长度、扇形半角、炮击半径分别绑定真实来源；最近邻与像素格对齐。不得用固定sc掩盖范围藏品。
- 参照轮廓确认后再接refMask；正式target需要judge/ref、同名origin、源文件哈希、源码符号/行号。当前没有target，不能称自动导出门禁已通过。
- 四禁图检查、轮廓裁限、core/deco对齐、队友核心一致、低档采样、同种子TRACE、实际录像都属于后续，不在本批声称通过。
- 复现：在本工作树运行 `D:/Anaconda/python.exe tools/pixelfx_fx/ref/irene_build_review.py`。只读本地来源，写本人的ref PNG/JSON/proof/manifest；不启动Godot。
- `irene_shape_manifest.json` 记录全部来源哈希、当前base快照、每张mask哈希和proof哈希，approval始终false，必须由协调人另行确认。
