# 水月形状约束审查包（11-03，未批准）

状态：已停止动画FX实现和导出；本轮仅参照、判定审计和静态轮廓提案。当前 runtime 分层候选不符合新增形状规范，仍未提交。此前导入、分层/low像素检查和12stage只验证旧分层候选，不是形状验收。`game/art/index.json` 仅本地、不提交。

## 真实原作证据与边界

- 主仓库本地 `E:/ArknightsSurvivors/build/prts_ref/_raw/mizuki/meta.json` 记录 `prefix=https://static.prts.wiki/spine38/`、`file=char/char_437_mizuki/char_437_mizuki/char_437_mizuki`；同目录有 `.skel/.atlas/.png`。本轮读取本地保存的PRTS来源记录，未重新联网验证远端，未把自绘FX标成PRTS。
- `E:/ArknightsSurvivors/build/prts_ref/mizuki/mizuki_info.json` 明确列出 Attack、Skill_1、Skill_2_Start/Idle/Loop/End。`attack_f01.png` 是 Attack t=.533333，`skill_f01.png` 是 Skill_1 t=.533333；两张已查看，是身体持伞动作，不能证明独立刀弧/爆炸外形。没有 Skill_3 轨，不能宣称已核实原引擎S3绑定。
- 原始 atlas:21–27 `C_Tentacle_1`，xy=(2,183)，34×173、不旋转；28–34 `C_Tentacle_2`，xy=(38,189)，36×167。819–839 是 `F_Umbrella_Open/Open_Back/Open_Front`，分别101×152、135×105、137×108。审查包额外附4张原尺寸1bit alpha证据，不重绘、不缩放；alpha阈值128。不是完整Spine网格变形或技能FX录影。
- `art/incoming/mizuki_runtime_manifest.json:16` 已说明触手是native C_Tentacle_1轮廓+既有6帧包络，不是完整native deformation。`art/archive/incoming_1028/mizuki_runtime_handoff.md` 的“已确认资源”是历史交接描述，不能扩展为本次新FX获批。
- S3批准的是方向：`docs/plans/2026-10-18-mizuki-s3-fx.md:3` 明确“整个技能范围内同步伸出触手、不随敌人位置生成、可画新触手”；:13 明确旧field是新生成特效、非原作拆包，:17 明确旧field不是精确碰撞边界。没有把旧生成图标成原作证据。
- 终结技自创水母：`docs/199_ult_proto.md:504–505` 记录用户认可上升想法、要求压缩爆炸；:509记录各自原地一起炸开、不收拢、不贴丝带触手。它们是本作设计方向，不能证明当前三片膜冠外形已获视觉批准。

## 六组招式：判定源与动态公式

JSON pointer 均相对 `game/data/characters/mizuki.json`；GD行号基于本工作树当前未提交候选。

| FX组 | 权威数据与GD | 实际形状/动态关系 | 当前不一致 |
|---|---|---|---|
| sweep 普攻 | `/blocks/attack/r`→`/base/swing_radius=112`；`/blocks/attack/half_deg`→`/base/half_base=75`；`/blocks/attack/stats/area,arc`；seg:57–58、154–176 | R=112×成长area×op_range×所有满足条件的r_mults；half=min(180°,75°+成长arc)，中心o.pos，朝向ang。响应3秒范围×1.5，见`/blocks/attack/r_mults/1`。 | JS硬写2.65rad=151.84°，不随成长arc；r=80+两项noise，运行时fit80，外缘可到84.5/80=1.05625R；中心绘制y=-10，碰撞中心却是o.pos。 |
| awaken S1强化伞击 | `/blocks/skills/0/attack_patch/r_mult`→`/base/s1_radius=1.3`；seg:166–176；附加冲击 `/blocks/skills/0/attack_patch/burst/r`→`/base/s1_burst_r=80`，seg:250–258、345–351 | 强化伞击R=上式×1.3，中性值145.6；half仍来自同一动态arc。附加冲击按每个命中敌人的dl.pos为圆心、半径dl.r；命中测试含敌人e.r，不是把画面核向外扩e.r。 | 当前awaken仅加厚同一手写弧，仍超判定和固定角；没有与80冲击半径绑定的专门core轮廓。强化伞击与命中圆不能混为一个形状。 |
| bind S2期间伞击 | 同 `/blocks/attack`；`/blocks/attack/interval_mults/0`只变间隔，`/blocks/attack/tentacle/stun/1`控制束缚；seg:154–176、907 | S2不单独扩大伞击半径/角度；仍R与half动态公式。S2/S3重叠由full优先，不能按颜色认判定。 | 当前仅重色/加厚，仍硬写151.84°及80+noise，未读数据。 |
| mirage S3全范围 | `/blocks/attack/full_circle/cond=skill_active:2`；`/blocks/attack/r_mults/0`→`/base/s3_radius=1.45`；seg:57、173–176 | half=PI，全圆；R=基础动态R×1.45，中性值162.4。技能重叠强化还可能再×1.3；不能固定只按162.4。 | 当前full弧虽360°，边缘仍外扩且y偏移；额外只随机3条触手并不代表已批准的“整片范围同步触手”方向。旧field仍在`characters/mizuki_s3_fx.gd:27–28`独立绘制，叠加关系也需审查。 |
| tendril 追击/留场/终结抓漏网 | `/blocks/attack/tentacle`；seg:236–245目标选择、282开始追击；留场 `/blocks/attack/tentacle/stake/r`→`/base/stake_r=60`，seg:327–330；ult_moves_b:1878–1883 | 单次追击是选定目标定点命中，不等于画面触手的面积伤害；留场才按中心s.pos半径sr检测。终结抓漏网：先在circle(c,R)内，再满足已扫扇区+0.05rad或距离≤300，按比例生命排序；本地触手图不应冒充判定圆。 | 当前程序钩形并非按native C_Tentacle_1 mask约束；scale_k=.6/.68/.8和ult1.2是视觉常量，没有说明是否指示留场sr60。需分别标主体轮廓与范围边缘，不能把触手高度当命中半径。 |
| bloom 爆发/起手光 | ult_moves_b:1690–1691、1810–1817、1865、1932起；S1冲击源同awaken行 | 终结主判定R=Bal(ult/mz_r,700)、span=Bal(ult/mz_arc,232°)，瞬时扫过角span×smoothstep(k)+0.05；60内例外全收。水母爆开是已标pre伤害的演出时点，不是每只另有一个“爆炸半径”；各水母位置、缩放由已有视觉模型给出。 | JS膜冠8+v.r×burst和噪声半径全手写；runtime每只0.7–0.9随机缩放，与主扫判定无半径关系。若作为纯演出必须标“非范围指示”；若作为命中圆则必须另接真实radius。当前同组还被cast/起手复用，语义不能一概当攻击圆。 |

终结技旧式残影另复用sweep，`ult_moves_b:1832` scale=R/160；Ult.strip渲染另乘PX。不是简单声称只有半径一半：PX=2时80像素对应R，但noise超边界依旧；151.84°的大块印章也不是动态扫前缘232°/已扫角的精确形状。

`tools/pixelfx_fx/targets_mizuki_ul.json` 当前没有JSON形状绑定或GD常量出处；三份JS仍是手写尺寸/轮廓，尚未读取批准mask。本轮没有修改这些动画实现。

## 静态提案与待批准边界

- `mizuki_sweep/awaken/bind/mirage.png`：纯自定义判定轮廓提案，直接读取本次JSON数值，中性状态下分别R112、145.6、112、162.4，角150°、150°、150°、360°；黑底白形，1bit。画布分别240/320/240/352平方，原点居中，避免S1/S3在旧240画布被裁。厚度14%仅为未批准的视觉选择。它们不是PRTS独立技能轮廓，也不是最终mask动画。
- `mizuki_tendril.png`：原始C_Tentacle_1原尺寸34×173 alpha轮廓；原点[17,172]是提议的本地底部锚点，不是已解码的Spine原生pivot。
- `mizuki_bloom.png`：暂停候选core第3帧、原420×300画布的1bit提案，origin[210,165]。自绘、未批准、不声称PRTS，也没有额外爆炸判定圈。
- `mizuki_shape_proposals.json` 写明每张画布、origin、证据等级、来源、SHA256。生产mask没有画origin十字；`mizuki_shape_review_proof.png` 单独红十字标原点，底部展示4张真实atlas部件。proof缩略仅供审阅，mask自身不缩放。
- 需协调人确认：①伞击是否继续采用当前自创刀弧，还是需更明确地采用官方伞体轮廓；②S3准确范围边缘如何与批准的整片触手结合；③native触手本地锚点；④自创水母爆发膜冠外形。缺少原作FX不是阻塞，可按明确标注的本作草图评审；轮廓获批前不接mask、不恢复动画/录像。
- 当前提案包未运行自动放射/同心圈/重复/持续白检查：静态轮廓审查不是动画导出验收；现有自动过滤也不能替代人审。

## 11-03成长规则补充

最新组合审查见 `mizuki_growth_review_1103.md` 和 `mizuki_shape_growth_review_proof.png`。新预算为全档900KB／低档300KB。旧sector提案画名义half75°；实际arc_hit在half上另加.15rad每侧、radius上加敌人e.r，详见enemies.gd:765–779。故原151.84°固定弧不是精确动态名义边缘，但不能声称其超过中性实际命中角167.19°；噪声核心超R及中心偏移的问题依然存在。E1当前拖距20而非旧docs91的40。
