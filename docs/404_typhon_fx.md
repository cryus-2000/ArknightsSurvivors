# 404 · 提丰 `typhon` 特效（转平面 + Noita 质感，11-22）

> 状态：**11-23 用户选 A（§8.1），A 已设为缺省（`fx/ty_dir` 缺省 1），全招式演示已发、等意见**；11-22 用户看演示后「提丰我都不满意」，全部特效要重做（协调人转达；数值版 h 不动）。§0–§5 是被否的第一版记录；§6–§7 是重做前的原作拆解。
> 原状态：已实装（2026-11-22，分支 `claude/op-typhon`）。协调人 11-22 转用户：数值定稿 h 版后开始做特效；主形 pixelfx、质感 Noita、同招元素 ≤ 3、不脏；E0 / E1 / E2 肉眼可分；守 docs/368；终结技可有一帧整屏冲击；力量感照裂地 v3（不规整、爆亮再冷却，不用规整放射 / 同心圈）。
> 依据：docs/402（设计稿）、docs/368（预算）、docs/270（光 / 颗粒标准）、docs/198（终结技对齐）、memory fx-style-pixelfx-noita / impact-fx-power / ult-impact-frame / gif-not-ingame。
> 开关：`fx/px_plane = 1`（缺省开）时由 `render/fx_pxplane_ty.gd` 接管；关着时仍是 seg_typhon 的程序占位。
> 原作对照：本机客户端 `battle/prefabs/effects/typhon.ab` 的 23 个 prefab 用 `tools/ref_fx/rebuild_prefab.py` 回放，关键帧 / mp4 在主仓库 `Claude outputs/typhon_ref/`（原作素材，不进 git / 包）。

## 0. 一页摘要

- **配色**：照原作——紫色系（暗紫 `#1e1030` → 紫 `#6b3fb3` → 浅紫 `#a57cf0` → 紫白 `#d9c6ff`）+ 白 `#f6f0ff`；箭身暗 `#3a2e45`、满层 / 钉影黑 `#0b0810`；S1 照地光冷蓝。不用红。
- **做法**：全部**运行时逐美术像素画**（2 世界像素格、15 fps 统一节拍，同其余 20 人的转平面口径），**不烤帧条、不贴原作贴图**；颗粒（白色小星、泥滴、黑三角碎片、上飘光点）走 fx_recipe 颗粒池，照地光走灯光预算。
- **E0 → E1 → E2**：精零只有紫箭 + 暗紫爆星；精一「锐如兽牙」叠满时箭身转黑、两侧黑影，命中爆星转黑芯、刺更长；精二「钉影」每第 3 箭在敌人影子里插一支黑箭，打中被钉目标时荡开一圈断弧涟漪。

## 1. 逐招配方

原作列 = 本机客户端回放看到的；每格「预警 / 出手 / 命中」写画面要什么。

| 招 | 原作（prefab） | 预警 | 出手 | 命中 | 元素（≤ 3） | 时长 |
|---|---|---|---|---|---|---|
| 普攻「猎矢」 | `attack_01_start`：弓口白色四芒星 + 圆光一闪；`attack_01_trail`：暗箭身、紫白箭头、身后紫色细丝尾；`attack_01_hit`：暗紫爆星 + 两三点白火星 | 无（普攻不预警，同全员） | 弓口白色四芒星（臂长 4 格，第二拍收成紫色短臂）；箭：箭头紫白 → 箭杆暗 → 箭羽浅，身后 6 格紫色细尾（隔格断续） | 暗紫爆星：5 根长短、角度错开的尖刺（刺根两格宽、往外收尖），白芯，3 拍亮紫 → 暗紫 → 短刺；2 点白色小星颗粒 | 四芒星 / 箭 / 爆星 | 出手 0.14 秒、命中 0.2 秒 |
| 天赋「重如沼泥」（停顿） | 无可用原作件（`typhon_buff_01` 回放成一团白，遮罩没还原，不作依据）；本作按「沼泥」画 | — | — | 第一次被技能箭打中的敌人脚下一圈泥色下沉纹（不规整扁圈，5 拍收小下沉、变暗）+ 3 粒泥滴 | 泥纹 | 0.34 秒 |
| 精一「锐如兽牙」满层 | 原作无（本作把「无视防御」做成看得见） | 1–4 层：箭头辉光随层数（同一箭，不加件） | 满层：箭身转黑、尾巴变长且两侧各一格黑影 | 爆星芯转黑、刺更长、多一根 | 黑箭（替换普攻箭） | 同普攻 |
| 精二「钉影」 | 原作无（取 SIE-Y 模组故事「两支长矢钉在影子上」） | — | 每第 3 箭为黑箭（粗一号） | 敌人脚下插一支黑箭（略斜、箭羽浅、尾端紫光按拍明暗，4 秒）+ 地上一圈断弧涟漪（白亮 → 紫 → 暗紫冷却）；此后她每次打中这名敌人，黑箭处再荡开一圈断弧涟漪（转发伤害） | 插地黑箭 / 断弧涟漪 | 黑箭 4 秒、涟漪 0.28 秒 |
| S1「迅捷打击·γ型」 | `skill_01_buff`：身边紫色小三角上飘 + 蓝色辉光 | 起手：弓口四芒星 + 6 粒紫色光点上飘 + 一盏冷蓝小照地光 | 生效 10 秒内身边三枚紫色小三角错拍上飘（同屏 3 枚） | 同普攻 | 紫三角 | 起手 0.3 秒；常驻 |
| S2「冰原秩序」 | `skill_02_start`：紫色十字星一闪；`skill_02_trail`：更亮的白紫箭头 + 两侧白色弯弧；`skill_02_hit`：暗紫爆星 + 紫色叉星 | 起手：弓口大四芒星（臂长 6）+ 身边四枚紫色叉星外扩 | 双箭；箭头两侧各两格浅紫弯须（原作白弧压暗，不成白块） | 爆星 + 两枚紫色叉星 | 白须箭 / 叉星 | 起手 0.27 秒；永久态只剩弯须 |
| S3「“永恒狩猎”」 | `start_03`：暗紫雾一闪；`start_02 / 05`：弓口紫白大星芒；`start_04`：白箭从天斜落；`mark_01 / 02`：目标紫芯 + 四枚白色透镜准星；`hit_01`：白箭竖插入地带白须；`hit_02`：暗紫裂星 + 黑碎片 | 起手 0.5 秒：弓口紫白星芒长到臂长 7、最后两拍闪白；脚下一圈稀疏暗紫雾点；0.3 秒一支白箭朝天射出 | 标记：目标身上紫色菱形芯 + 上 / 下 / 左 / 右四枚白色透镜准星（刚标上 4 拍从外往里收）；每轮 5 支白箭从左上方斜落（2 拍） | 箭竖插入地、两侧白须（4 拍白 → 紫冷却）+ 落点暗紫裂星（黑刺）；一盏小照地光 | 星芒 / 准星 / 落箭 | 起手 0.5 秒；每轮 0.42 秒 |
| 节点 1「空间涟漪」 | 原作无（档案「箭矢让周遭空间发生微小的波动」） | — | — | 主目标处一圈细断弧涟漪（比钉影的稀） | 断弧涟漪 | 0.28 秒 |
| 节点 5B「影子陷阱」 | 原作无（同上模组故事） | — | 地上一圈稀疏暗影点（按拍流动）+ 中心一支小黑箭 | 踩入的敌人停顿（玩法） | 影点 / 小黑箭 | 3 秒 |
| 终结技「冰原的影子」 | 原作无（本作新增，取 S3 起手的大星芒与白色弯弧） | 拉弓 0.45 秒：弓口紫白星芒长到臂长 14、末段闪白；两道白色弯弧（弓弦）往后收；脚下稀疏暗紫雾 | 黑色巨箭 0.15 秒贯穿全屏：白色箭头（14 格长、最宽 13 格）、箭身 5 格宽（第一拍白热芯 → 冷却成黑 → 暗紫，外沿紫边）；**冲击帧**（框架 `ult.impact`，整屏白 + 黑剪影 ≤ 6 帧）+ 3 px 0.12 秒轻震 | 沿线被钉的敌人脚下各插一支黑箭（1.5 秒）；0.9 秒起沿线每隔 120 依次炸开：中心白热一点 + 5–6 道不规整分叉裂纹（每道三折、一半分叉），白 → 紫白 → 紫 → 暗紫冷却，叠一圈断弧涟漪 + 两片黑三角碎片 | 巨箭 / 插地黑箭 / 地裂涟漪 | 1.45 秒 |
| 连携「狩猎灾异」 | 原作无 | — | 一支加粗重箭 0.1 秒飞到那片敌群里最重的敌人（黑身紫边、白头），箭痕 0.2 秒淡掉 | 黑芯大爆星 + 插地黑箭（1 秒）+ 断弧涟漪 | 重箭 / 插地黑箭 | 0.6 秒 |

**不规整的做法**（docs/368 §C 第 6 条）：爆星的刺、断弧涟漪的缺口与半径抖动、裂纹的折角与分叉、雾点的位置全部按件的哈希种子散开，同一招两次画出来不一样；没有规整放射线，也没有同心圈（涟漪一次只有一圈断弧，按拍外扩、变暗）。

**有意没照搬的原作件**：`skill_02_buff_01 / 02`、`skill_03_buff_01 / 02` 是技能期间罩在她身上的暗紫圆球光罩（紫边、白色高光），照搬就是一整块半透明圆盘常驻在人身上（docs/368 §C 第 2 条、memory gif-not-ingame 禁止），改成 S1 紫三角 / S2 弯须箭 / S3 弓口星芒这些小件表达「技能中」。

## 2. 接线（只画）

- `render/fx_pxplane_ty.gd`（新）：事件 → 一次性件；地面层（泥纹、涟漪、雾点、裂纹、黑箭影、陷阱）、立起层（箭、命中爆星、插地黑箭、落箭、四芒星、叉星）、上层（S1 三角、S3 标记、蓄力星芒、巨箭、连携重箭）。
- `render/fx_pxplane.gd`：IDS 加 `typhon`、`owns_id` 名单、`_ty()` 懒加载；`ev / draw_floor / draw_over / sort_items / draw_rt` 各一行转发（运行时件键 `tyrt`）。
- `data/fx_pxplane/typhon.json`（新）：颗粒 / 照地光 / 受击反应色（受击闪色用浅紫灰 `#8a76b0`：深紫闪会把白色敌人整只染成紫块）。
- `characters/blocks/seg_typhon.gd`：节点 1 的涟漪改发 `ty_ripple` 事件（原来发通用 `node_cue` 圆环）。
- 终结技：`run/ult_ty.gd`（新，方向类，判定 + 事件）、`run/ult_moves.gd`（MT 分派 5 处）、`data/ult_text.json`（提丰一条：终结技 / 连携名与说明，英文名留空——原作模组英文名未查证）。
- 连携：`run/skill_link.gd`（`l_typhon`、KIND4 附加、颜色、`_ty_heavy`）、`run/ult.gd`（连携名表一项）。
- `game/data/characters/typhon.json`：`fx_elements`。
- `characters/blocks/vis_growth.gd`：额外弹交给转平面画的名单加 `typhon`。
- 审片：`tools/typhon_fx_rec.py`（照 ling_fx_rec.py，不混音）。

## 3. 预算（docs/368 速查表）

- 静态：**没有帧条**（0 张 / 0 MB），远在硬上限内；`fx_elements` 每招 ≤ 3。音效没做（下一步，原作提丰音效可进包，memory canon-audio-ok）。
- 运行时：本机只录了演示；`fx_budget_runtime.py new --op typhon`（帧时 / 覆盖）要 GCP 跑 cover，**本轮未跑**，列待办。演示里亮度最高的是终结技冲击帧（框架件，不计入）和 S3 / 终结技蓄力星芒（只有弓口一点）。
- 每拍上限：命中爆星 4 处、泥纹 3 处、涟漪 2 处、一轮箭雨 6 支、件池 96。

## 4. 演示与自查

- 演示：`build/typhon_fx/typhon_all.mp4`（图鉴演示，1280×720，30 帧、原速原色、静音）：普攻 E0 / E1 / E2 → S1 E0 / E1 / E2 → S2 E1 / E2 → S3 E2 → 终结技 E2 → 连携实战段（能天使当队长、提丰在队，种子 11，31.5 秒连携亮起）。
- 交片前逐帧自查改掉的：S2 弯须原来是白色四行成梳状白块 → 压成两侧各两格浅紫；命中爆星太细、被白色敌人的受击白闪盖住 → 刺根两格宽、改暗紫、排在敌人之上；S3 每轮照地光过大成一片白盘 → 70 / 0.2；后期额外弹画成一排白线 → 小一号暗箭；终结技巨箭像一条细线、箭头在冲击帧前就飞没了 → 箭身 5 格宽、箭头保留 0.3 秒、第一拍白热芯；技能起手照地光在她身上成一团紫晕 → 全部减半；受击闪色深紫 → 浅紫灰。
- 第二轮自查（看完整片后）：精一满层黑箭在暗地面上看不出 → 黑影两侧改成紫边；精二插地黑箭被白色敌人和暗地面吃掉 → 加长到 12 格、一侧紫边、尾端紫光提亮；多处同时命中撒的白色小星连成一片白屑 → 每拍只撒一处；后期额外弹（散射）仍画成一排白线 → `vis_growth.draw` 的转平面名单加 `typhon`（交给本节画暗色小箭）；S1 紫三角压在她紫发上看不出 → 挪到身体两侧、放大成三行三角。
- 第三轮：命中 / 插箭照地光在怪群上叠成一片蓝白光 → 每拍至多一盏、强度减半；插地黑箭在密集怪群里被周围敌人盖住 → 排序抬到周围敌人之上。
- 演示局限（不是提丰的件）：图鉴演示的敌人是密集的白色骨鱼群，受击 / 死亡时自带白色碎屑和整只白闪，会盖住一部分命中件；连携段是实战局（能天使当队长）。
- 已知（共用框架，不是提丰自己的件）：终结技冲击后的灰色碎块 / 白色尘团来自共用 `ult.impact` 的颗粒（docs/370 §5 令也报过）；起手前的暗场放射线是共用的终结技起手演出。

## 5. 待办

- 音效（原作 `typhon` 系录音截短，普攻 / 命中 / 三技能 / 终结技）。
- `fx_budget_runtime.py new --op typhon`（GCP cover + 本机帧时）。
- 技能图标、头像眼睛对齐。

## 6. 重做准备：原作提丰客户端特效拆解（11-22，协调人「先做不出画面的准备」）

来源：本机客户端 `battle/prefabs/effects/typhon.ab`（70 个 prefab，其中 23 个基础款，其余是 summer / wild 皮肤款，不用），`tools/ref_fx/rebuild_prefab.py` 导出层级 dump，`tools/ref_fx/prefab_table.py` 拆成逐层表（§7）；提丰专属贴图在主仓库 `build/ark_ref/typhon/_tex/`（原作素材，只作参照，不进 git / 包）。尺寸单位：原作 1 单位 ≈ 一格。

### 6.1 原作的通用手法（每一招都这样搭）

1. **亮芯 + 暗底**：每个命中 / 出手件都是「白色主形（`star_05` 锐角爆星 / `star_29` / `star_144`）+ 紫色加亮辉光（`fg01` `#b970d3` 23–47%，0.2 秒）+ 一层暗紫底（`bg01` `#16052b` 23–31%，0.5–0.6 秒，比亮件晚消失）」。亮的先没、暗的后褪，就是原作的「爆亮再冷却」。
2. **白色为主形，紫色只做辉光和描边**：箭、爆星、拖尾带、刺片的本体都是白 / 灰白（`#c8c8c8`–`#ffffff`），紫色（`#cab9ff` / `#b970d3` / `#7b50e8`）只在加亮层、溶解边和暗底上。
3. **刺片 `typhon_spike`**（白色菱形刺 + 紫色尾尖，溶解材质、按速度拉伸）：命中时 3–7 片往外飞 0.1–0.5 秒，是提丰命中的标志件。
4. **箭有体积**：箭是一根带黑色箭头和箭羽的白色长箭网格（`typhon_arrowhead02`，自带下方几道白色细弧），外面一层沿箭身溶解的紫白光（`typhon_mask` `#cab9ff` 54%），再拖一条 0.3 秒的白色拖尾带（`typhon_trail02`），身后按飞行距离撒白色碎星（`star_56`）。
5. **S3 的箭雨更重**：天降箭（`start_04` / `hit_01`）在普通箭之外多一个紫白锯齿箭头（`typhon_arrowhead01`）、2–4 条白色纤维状拖尾带（`typhon_trail169` / `trail_166` / `trail_94`，0.35–0.5 秒），沿途按距离甩出一串紫色调的**黑色小箭头**（`typhon_arrowup` 粒子，拉伸）；S3 命中多 6 道**黑色拉伸火星**（`#000000`）+ 8 粒紫色快火星。

### 6.2 逐招拆解

| 招 | 原作 prefab | 层（按出现顺序，括号 = 延迟 / 寿命 / 数量） | 读法 |
|---|---|---|---|
| 普攻出手 | `attack_01_start` | 紫辉光 `#b970d3` 29%（0 / 0.2）· 白色环网格 `flow_102`（0.03 / 0.4）· 白色火光星 `star_29`（0.03 / 0.3）· 一道拉伸白线 `trail_08`（速度 3）· 6 道白色速度线（0 与 0.02 各 3 道，0.3–0.7）· 暗紫底（0 / 0.6） | 弓口一圈白环 + 白星，带几道往前冲的速度线 |
| 普攻箭 | `attack_01_trail` | 白色长箭网格（黑头黑羽）· 紫白溶解光罩 `#cab9ff` 54% · 暗底 `#050009` 30% · 白色拖尾带 0.3 秒 · 白色碎星（0.3 秒后起，每单位距离 1 粒，0.5–1.3 秒） | **白箭 + 白拖尾**，不是暗箭 |
| 普攻命中 | `attack_01_hit` | 紫辉光（0 / 0.2）· **白色锐角爆星 `star_05`**（0 / 0.3，1 单位）· 3 片刺片 `typhon_spike`（0.03 / 0.15–0.33，速度 1–2）· 暗紫底（0 / 0.5）· 4 粒白火星（0.03 / 0.65–1，速度 2–6） | 白爆星压在暗紫底上，三片白紫刺片飞出 |
| S1 | `skill_01_buff`（循环） | 蓝紫火苗 `fire_01` `#3610ff` 加亮（每秒 15，拉伸）· 紫辉光 `#bc52ff` 29% · 两条绕身光带 `trail_01 / 02`（`#9381f1` / `#7b53df`）· 白色光点上飘（每秒 7.5，速度 1–10） | 身上蓝紫火苗 + 绕身光带 + 上飘白点 |
| S2 起手 | `skill_02_start` | 同普攻出手 + 5 片紫粉刺片 `#e8aaff`（速度曲线 ×10）往前射 | 普攻出手的加强版，多一束刺片 |
| S2 箭 | `skill_02_trail` | 白箭网格（0.09 秒拖尾带）· 紫白锯齿箭头 `typhon_arrowhead01` `#625686` · 紫白光罩 · 灰色底带（0.2）· 白色拖尾带 0.33 秒 · **两条弓形白弧** `typhon_bow01`（0.26 秒）· 白色碎星（每单位 2 粒） | 箭头换成紫白锯齿头，箭两侧拖两道白色弓弧 |
| S2 命中 | `skill_02_hit` | 紫辉光 · 白色大爆星 `star_144`（0.4 秒，1.3 单位）· 白色锐角爆星 `star_05`（0.3）· 4 片刺片 · 暗紫底 · 4 + 5 粒白火星（速度 5–10 / 2–6） | 普攻命中的放大版，两层白星 |
| S2 持续 | `skill_02_buff_01 / 02`（循环） | 紫辉光 11% · 背后流光网格 `flow_69` · 身前流光网格 `flow_38/76` · 暗紫底 · 白星上飘（每秒 4） | 罩在身上的暗紫光罩（§1 已说明不照搬整块圆盘） |
| S3 起手 1 | `skill_03_start_01` | 两张弓形白弧网格 `typhon_bow01`（溶解，2 秒）· 白色碎星每秒 8 | 弓身两侧的白色弓弧 |
| S3 起手 2 / 5 | `skill_03_start_02 / 05` | 紫色星 `star_57` `#7b50e8`（1.5 秒、1.5 单位）· 白色放射环 `ray_57`（3.5 单位，每秒 6）· 暗紫底 · 白色拉伸火星（每秒 40，往回吸）· 紫色大星 `star_144`（2.2 单位） | 弓口蓄满：紫色大星芒 + 一圈白色放射光，火星往弓口吸 |
| S3 起手 3 | `skill_03_start_03` | 普攻出手放大 2 倍（紫辉光 47%）· 5 片刺片 · 4 团白色气流网格 `flow_13_2` | 朝天放箭那一下 |
| S3 天降箭 | `skill_03_start_04` | 白色气流网格（`typhon_arrowhead` 遮罩）· 白箭 · 紫光罩 · 紫白锯齿头 · 4 条白色拖尾带（0.4–0.5 秒，纤维状 / 细丝状）· 白碎星 · **沿途甩出的紫黑小箭头**（每单位 1 个，拉伸） | 一支很重的白箭斜落，身后一束白纤维拖尾和一串黑箭头 |
| S3 标记 1 | `mark_01`（循环） | `typhon_mark`（紫色四芒十字 + 中心菱形，47%）· 紫色辉光 `#5c3cae` 19% | 目标身上一枚紫色十字准星 |
| S3 标记 2 | `mark_02`（循环） | 4 根紫色细刺 `trail_191` `#67428e` 86%（上下左右）· 两圈白色细环 `flow_102` | 四根紫刺夹住目标 + 两圈白细环 |
| S3 落箭 | `skill_03_hit_01` | 同天降箭（竖插版）+ 沿途紫黑小箭头 | 箭插地时白纤维拖尾还挂在上面 |
| S3 命中 | `skill_03_hit_02` | 紫辉光 31% · 白色大爆星（2 单位）· 白色锐角爆星（1.4）· **7 片刺片** · 暗紫底（1.6 单位、0.6 秒）· **6 道黑色拉伸火星**（速度 3–8）· 8 粒紫色快火星 `#c595ff`（速度 10–15） | 最重的命中：白星 + 黑火星 + 紫火星炸开 |
| S3 持续 | `skill_03_buff_01 / 02`（循环） | 紫色流光网格 `#643fc3` · 两道紫色镜头光 `ray_84` · 紫粉烟团 `typhon_smoke01` · 黑色碎星下落 · 武器发光 `typhonmask02` `#a872f7` | 身上紫烟 + 巨弓发紫光 |
| 出场 | `birth_01` | 紫色拉伸雨滴 `#8528ca`（每秒 30）· 紫色流光网格 · 暗紫碎星 | — |

### 6.3 第一版和原作差在哪（对照用户 / 协调人 11-22 的意见）

| 问题 | 第一版做了什么 | 原作是什么 |
|---|---|---|
| 普攻的箭几乎看不见 | 箭身暗（`#3a2e45`）、11 格、1 格宽，只有箭头一点紫白 | **白色长箭** + 紫白光罩 + 0.3 秒白色拖尾带 + 身后碎星：整支箭是画面里最亮的东西 |
| 命中看不清 | 暗紫尖刺爆星（被白色敌人的受击白闪盖住） | **白色锐角爆星压在暗紫底上**，3 片白紫刺片飞出，4 粒白火星 |
| 终结技黑箭是一条细紫线 | 5 格宽黑带 + 白头，0.15 秒飞完 | 原作没有终结技；最接近的是 S3 天降箭：白箭 + 紫白锯齿头 + 一束 4 条白纤维拖尾 + 沿途甩黑色小箭头——「黑」应落在甩出的小箭头和黑火星上，箭本体是白的 |
| 炸点是土褐色斑块、看着脏 | 共用 `ult.impact` 的灰褐碎石颗粒 + 大照地光 | 原作 S3 命中：白星 + 黑色拉伸火星 + 紫色快火星，没有碎石；终结技应关掉共用碎石、自己出白星 / 黑火星 |
| 涟漪是规整的星形 | 断弧涟漪 + 5–6 道裂纹（裂纹从中心放射，读起来是星形） | 原作没有涟漪件；「空间波动」可改用原作的白色细环 `flow_102`（mark_02 那种两圈细环）或气流网格 `flow_13_2`，不画放射裂纹 |
| E0–E2 看不出区别 | 精一只换箭身颜色（暗 → 黑）、精二是插地小黑箭 | 原作没有精英化差异；可借原作现成的分级：普攻命中（3 刺片）→ S2 命中（两层白星 + 4 刺片）→ S3 命中（7 刺片 + 黑 / 紫火星）、普攻箭 → S2 箭（锯齿头 + 弓弧）→ S3 箭（纤维拖尾 + 黑箭头） |

## 8. 重做样张：三个方向（11-23，等用户选）

用户 11-23：① 各技能之间区别不大；② 二技能开了要换动作（原作 S2 期间另一套 Spine）；③ 三技能要射出一阵剑雨（原作 S3 有对应动作和特效）。接手会话按 §6 拆解出三个方向，**只出样张，选定前不改游戏缺省**（`fx/ty_dir` 缺省 0 = 被否的第一版）。

- 换动作（三个方向共用，已接入）：S2 生效 / 永久后待机换 `s2perm`（原作 `Skill_2_2_Idle` 平端巨弓）、普攻换 `s2atk`（`Skill_2_2_Loop` 放箭 → 举弓过顶换箭，本次新转）；S3 有弹药时待机换 `s3idle`（`Skill_3_Idle` 半跪，本次新转）、每轮箭雨换 `s3loop`（`Skill_3_Loop` 斜上放箭）。`seg_typhon.ty_anim_state`（纯画面，帧数同为 8、出手 f4，判定不动），`typhon.json extra_sprites` 负责加载。
- 剑雨：每轮除了 5 支真伤害的箭，标记周围再落 9 支纯画面的箭（错开 0.03 秒），形成「一阵」。
- 终结技：新方向下关掉共用 `ult.impact` 的灰褐碎粒 / 烟尘（`act.no_debris`，11-22 嫌脏的来源），冲击大灯半径 320 → 160；炸点由各方向自己画。

| 招 | A 白羽紫晕（照原作） | B 黑矢影猎 | C 冰原寒星 |
|---|---|---|---|
| 普攻 | 白色长箭（黑羽）+ 一侧紫白光罩 + 白色拖尾带；命中白色锐角爆星压暗紫底刺 + 3 片白紫刺片 | 黑箭（白热箭尖、一侧紫边）+ 身后 3 道错位紫色残影；命中墨刺爆裂 + 白芯一闪 | 菱形冰棱箭 + 下坠霜点；命中冰晶碎裂（菱形冰片外飞、逐拍冷却） |
| S1 | 身体两侧蓝紫火苗（原作 `fire_01`）+ 箭尾转冷蓝 | 身边黑羽上飘 + 残影加到 5 道 | 身边雪点上飘 + 霜尾加长 |
| S2 | 锯齿箭头 + 两道白色弓弧（原作 `typhon_bow01`），命中叠一层小星 | 箭头两侧一对黑翼，命中刺更多 | 三叉冰棱（两侧各一枚小冰棱并飞），命中地面冒冰刺 |
| S3 剑雨 | 一片白箭从左上斜落，白色纤维拖尾，沿途甩黑色小箭头；落点白星 + 黑火星 | 黑箭垂直落下插成一片箭林，0.9 秒后散成紫点 | 天上先亮一片星，星化流矢坠落，落点冰刺簇 |
| 终结技 | 白色巨箭（锯齿头）+ 4 条纤维拖尾 + 沿途甩黑箭头；炸点白星 + 黑火星 | 7 格宽黑色巨箭 + 地上长影 + 沿线一排插地黑箭 | 冰白巨箭 + 沿线依次隆起冰刺 |
| 颜色 | 白 / 紫 / 黑（原作色） | 黑 / 紫 / 白热点 | 白 / 冰蓝 / 深蓝（偏离原作紫色，萨米冰原题材） |

- 样张：`build/typhon_fx2/dir_A|B|C.mp4`（各 10 秒：普攻 → S1 → S2 → S3 → 终结技，1280×720、30 帧原速原色、静音）、`dir_*_sheet.png`（每招 3 帧、2 倍裁切）、`typhon_ref_compare.png`（原作 Spine 动作 + 原作特效关键帧）。录制 `tools/typhon_fx_dir.py all`；原作 Spine 参照帧 `build/typhon_fx2/spine_ref/`（不进 git）。
- 已知：图鉴演示的白色骨鱼受击 / 死亡整只白闪会盖住一部分命中件（共用，不是提丰的件）；E0 / E1 / E2 差异本轮没动（等方向定了再做）；音效未做。

### 8.1 用户选 A 之后（11-23）

用户：照 A 做；射箭动作和出箭时机不合（有光有动作、没有箭）；E0–E2 区别没做；终结技太平；S1、S2 看不到；S3 画一个圆作范围。

- **出箭对不上**：逐帧看普攻是对的（出手帧放箭）；问题在 S3——每轮她斜上放箭（`s3loop`）却没有箭往天上飞，箭雨直接从天上落。现在每轮先从弓口斜上射出一支白箭（`upshot2`，0.24 秒）+ 弓口闪光，箭雨晚 0.2 秒落下。
- **看不到 S1 / S2 的另一半原因**：图鉴演示镜头 `gallery/demo_zoom` 缺省 0.68，录成 1280×720 后实际只有实机的约 0.57 倍，所有特效都缩到一半多。审片改用 `demo_zoom=1.2`（≈ 实机战斗尺寸）录。
- S1：脚边两侧六簇蓝紫火苗从地上窜起（贴身画会和衣服混在一起）+ 肩上蓝火星；起手一圈火苗猛窜（`s1burst`）；箭头 / 拖尾冷蓝。
- S2：身前身后两道白色弓弧（不闭合，避免成圈）+ 三颗白色小星上飘（原作 `skill_02_buff`）；起手两道弓弧往外张开（`s2burst`）；箭上两道白弧改成往后张开不闭合。
- S3：标记周围 `s3_r`（100）的虚线范围圈（四个白刻度、慢转），每轮落箭时亮一下（用户 11-23 要求，是本作唯一的圈）。
- E0 / E1 / E2：精零白箭；精一「锐如兽牙」1–4 层箭头后亮 1–4 对紫色倒刺，满层黑杆白边、紫黑长拖尾、命中黑芯；精二「钉影」那一箭更粗更长、一侧白边，敌人影子里斜插一支大黑箭（白羽三格宽、箭根紫光按拍），之后打中被钉的敌人时箭根爆小白星（替代原来的涟漪圈）。
- 终结技：拉弓时四周白点往弓口吸（`gather`）；巨箭 9 格宽白芯、26 格长锯齿头、六条纤维拖尾、沿途甩出的黑箭头往两侧飞散；沿箭道一条不规整主裂 + 隔段分叉的地裂（`lcrack`，白热 → 紫 → 暗紫）；沿线炸点更大（`s` 4）；共用碎粒 / 烟尘仍关着。
- 演示：`build/typhon_fx2/typhon_A_full.mp4`（普攻 精零 / 精一 / 精二 → S1 → S2 → S3 → 终结技，19 秒，1280×720、30 帧原速原色、静音、`demo_zoom=1.2`）+ `typhon_A_full_sheet.png`；`tools/typhon_fx_dir.py full`。
- B / C 的代码还在（`fx/ty_dir=2/3` 可看），定稿时删。

## 7. 附：原作逐层表（`tools/ref_fx/prefab_table.py --all` 原样输出）


#### `typhon_attack_01_hit`（收尾 0.5s，循环 否）

| 层 | 延迟 | 寿命 | 尺寸 | 速度 | 发射 | 上限 | 起始色 | 变色 | 变大 | 贴图 | 混合 | 渲染 | 拖尾 | 循环 |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| static_offset/rotation_y | 0 | 1 | 1 | 0 | - | 1 | #ffffff/100% |  |  | - | 透明 | 朝镜头 |  |  |
| static_offset/rotation_y/fg01 (4) | 0 | 0.2 | 0.8 | 0 | t0×1 | 1 | #b970d3/23% | 是 | 是 | star_02 | Additive | 朝镜头 |  |  |
| static_offset/rotation_y/hit01 (4) | 0 | 0.3 | 1 | 0 | t0×1 | 1 | #ffffff/100% | 是 | 是 | star_05 | 透明 | 朝镜头 |  |  |
| static_offset/rotation_y/spike01 (4) | 0.03 | 0.33–0.15 | 0.2–0.5 | 1–2 | t0×3 | 3 | #868686/100% | 是 | 是 | mask_15_C 1,typhon_spike | Dissolve AB (VertexColor Major) | 拉伸 |  |  |
| static_offset/rotation_y/bg01 (4) | 0 | 0.5 | 0.8 | 0 | t0×1 | 1 | #16052b/23% | 是 | 是 | star_02 | AlphaBlend | 朝镜头 |  |  |
| static_offset/rotation_y/Sparks | 0.03 | 1–0.65 | 0.2–0.4 | 2–6 | t0×4 | 4 | #ffffff/100% | 是 | 是 | star_56_1 | AlphaBlend | 朝镜头 |  |  |

#### `typhon_attack_01_start`（收尾 ?s，循环 否）

| 层 | 延迟 | 寿命 | 尺寸 | 速度 | 发射 | 上限 | 起始色 | 变色 | 变大 | 贴图 | 混合 | 渲染 | 拖尾 | 循环 |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| static_offset/fixed | 0 | 1 | 1 | 0 | - | 1 | #ffffff/100% |  |  | - | 透明 | 朝镜头 |  |  |
| static_offset/fixed/adjust | 0 | 1 | 1 | 0 | - | 1 | #ffffff/100% |  |  | - | 透明 | 朝镜头 |  |  |
| static_offset/fixed/adjust/fg01 (4) | 0 | 0.2 | 0.9 | 0 | t0×1 | 1 | #b970d3/29% | 是 | 是 | star_02 | Additive | 朝镜头 |  |  |
| static_offset/fixed/adjust/Ring01 (2) | 0.03 | 0.4 | 0.5 | 0 | t0×1 | 1 | #ffffff/70% | 是 | 是 | flow_102,trail_145 | 叠加 | 网格 |  |  |
| static_offset/fixed/adjust/Fire (1) | 0.03 | 0.3 | 0.4 | 0 | t0×1 | 1 | #ffffff/100% | 是 | 是 | star_29 | Additive | 朝镜头 |  |  |
| static_offset/fixed/adjust/ci | 0.03 | 0.3 | 0.3 | 3 | t0×1 | 1000 | #818181/100% | 是 | 是 | trail_08 | AlphaBlend | 拉伸 |  |  |
| static_offset/fixed/adjust/suduxian (3) | 0 | 0.3–0.7 | 0.7–0.2 | 0–0 | t0×3 t0.02×3 | 1000 | #ffffff/52% | 是 | 是 | trail_08 | 透明 | 拉伸 |  |  |
| static_offset/fixed/adjust/bg01 (4) | 0 | 0.6 | 0.6 | 0 | t0×1 | 1 | #16052b/23% | 是 | 是 | star_02 | AlphaBlend | 朝镜头 |  |  |

#### `typhon_attack_01_trail`（收尾 0.0s，循环 否）

| 层 | 延迟 | 寿命 | 尺寸 | 速度 | 发射 | 上限 | 起始色 | 变色 | 变大 | 贴图 | 混合 | 渲染 | 拖尾 | 循环 |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| static_offset/fixed/adjust/bullet | - | - | - | - | 网格 | - | #c8c8c8/100% |  |  | typhon_arrowhead02 | AlphaBlend | 网格 |  |  |
| static_offset/fixed/adjust/glow01 | - | - | - | - | 网格 | - | #cab9ff/54% |  |  | mask_15_C,typhon_mask | Dissolve Add | 网格 |  |  |
| static_offset/fixed/adjust/bg01 | - | - | - | - | 网格 | - | #050009/30% |  |  | star_02 | AlphaBlend | 网格 |  |  |
| static_offset/fixed/adjust/Trail (1) | - | 0.3s | - | - | 拖尾带 | - | #ffffff/100% |  |  | mask_67,typhon_trail02 | 透明 | 拖尾带 | 是 |  |
| static_offset/fixed/adjust/star | 0.3 | 0.5–1.3 | 0.1–0.25 | 0–0 | 1/单位距离 | 1000 | #ffffff/52% | 是 | 是 | star_56 | AlphaBlend | 朝镜头 |  | 是 |

#### `typhon_birth_01`（收尾 ?s，循环 否）

| 层 | 延迟 | 寿命 | 尺寸 | 速度 | 发射 | 上限 | 起始色 | 变色 | 变大 | 贴图 | 混合 | 渲染 | 拖尾 | 循环 |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| static_offset/rotation_y/adjust/smoke | - | - | - | - | 网格 | - | #b699ff/100% |  |  | tmp_mask_02,trail_73 | Dissolve Add UVTween | 网格 |  |  |
| static_offset/rotation_y/adjust/Trail (2) | - | 0.4s | - | - | 拖尾带 | - | #ffffff/100% |  |  | mask_67,trail_28 | 叠加 | 拖尾带 | 是 |  |
| static_offset/rotation_y/adjust/drop_ab_01 (3) | 0 | 0.2–0.7 | 0.7–1.5 | 5–10 | 30/秒 10/单位距离 | 1000 | #8528ca/100% | 是 | 是 | star_97 | 透明 | 拉伸 |  |  |
| static_offset/rotation_y/adjust/Trail_bg | - | 0.5s | - | - | 拖尾带 | - | #ffffff/100% |  |  | mask_67,trail_67 | 透明 | 拖尾带 | 是 |  |
| static_offset/rotation_y/adjust/flow01 (1) | 0 | 0.67 | 1.5 | 0 | t0×1 | 1 | #6146cc/94% | 是 |  | mask_30,flow_68 | 透明 | 网格 |  |  |
| static_offset/rotation_y/adjust/star (1) | 0.3 | 0.5–1.3 | 0.1–0.3 | -3–-7 | 3/单位距离 | 1000 | #715d94/51%~#1c0834/47% | 是 | 是 | star_56_1 | AlphaBlend | 朝镜头 |  | 是 |

#### `typhon_buff_01`（收尾 0.5s，循环 是）

| 层 | 延迟 | 寿命 | 尺寸 | 速度 | 发射 | 上限 | 起始色 | 变色 | 变大 | 贴图 | 混合 | 渲染 | 拖尾 | 循环 |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| static_offset/rotation_y | 0 | 1 | 1 | 0 | - | 100 | #ffffff/100% |  |  | - | 透明 | 朝镜头 |  | 是 |
| static_offset/rotation_y/Line01 (2) | 0 | 1–1.6 | 0.1–0.25 | 1.1–0.7 | 3/秒 | 3 | #7859c4/86% | 是 | 是 | typhon_arrowup | 透明 | 朝镜头 |  | 是 |
| static_offset/rotation_y/flow | 0 | 1 | 1 | 0 | 100/秒 | 1 | #886aff/100% |  |  | mask_67,flow_102,flow_72 | 叠加 | 网格 |  | 是 |

#### `typhon_skill_01_buff`（收尾 0.5s，循环 是）

| 层 | 延迟 | 寿命 | 尺寸 | 速度 | 发射 | 上限 | 起始色 | 变色 | 变大 | 贴图 | 混合 | 渲染 | 拖尾 | 循环 |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| static_offset/fixed | 0 | 5 | 1 | 5 | - | 1000 | #ffffff/100% |  |  | - | 透明 | 朝镜头 |  | 是 |
| static_offset/fixed/huoyan | 0 | 0.25–0.55 | 0.15–0.3 | 0.1–0.5 | 15/秒 | 1000 | #3610ff/100% | 是 | 是 | fire_01 | Additive | 拉伸 |  | 是 |
| static_offset/fixed/glow | 0 | 1–0.75 | 1.5–1.5 | 1–1 | 2/秒 | 1000 | #bc52ff/29% | 是 | 是 | star_02 | Additive | 网格 |  | 是 |
| static_offset/fixed/liangsechaorao (1) | 0 | 0.25–0.65 | 0.4–0.55 | 0–0 | 4/秒 | 1000 | #9381f1/100% | 是 | 是 | trail_02 | Additive | 网格 |  | 是 |
| static_offset/fixed/huangsechaorao (1) | 0 | 0.25–0.65 | 0.4–0.5 | 0–0 | 5/秒 | 1000 | #7b53df/43% | 是 | 是 | trail_01 | AlphaBlend | 网格 |  | 是 |
| static_offset/fixed/lizi | 0 | 0.25–0.75 | 0.15–0.4 | 1–10 | 7.5/秒 | 1000 | #ffffff/100% | 是 | 是 | star_01 | AlphaBlend | 朝镜头 |  | 是 |

#### `typhon_skill_02_buff_01`（收尾 0.5s，循环 是）

| 层 | 延迟 | 寿命 | 尺寸 | 速度 | 发射 | 上限 | 起始色 | 变色 | 变大 | 贴图 | 混合 | 渲染 | 拖尾 | 循环 |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| static_offset/rotation_y | 0 | 25 | 1 | 0 | - | 1 | #ffffff/100% |  |  | - | 透明 | 朝镜头 |  | 是 |
| static_offset/rotation_y/adjust (1) | 0 | 25 | 1 | 0 | - | 1 | #ffffff/100% |  |  | - | 透明 | 朝镜头 |  | 是 |
| static_offset/rotation_y/adjust (1)/fg01 (1) | 0 | 2 | 2 | 0 | 100/秒 t0×0 | 1 | #5d4b8a/11% |  |  | star_02 | Additive | 朝镜头 |  | 是 |
| static_offset/rotation_y/adjust (1)/back01 | 0 | 2 | 1.3 | 0 | 100/秒 | 1 | #ffffff/100% | 是 |  | mask_23,flow_69,fire_58 | 透明 | 网格 |  | 是 |
| static_offset/rotation_y/adjust (1)/front | 0 | 2 | 0.5 | 0 | 100/秒 | 1 | #ffffff/100% | 是 |  | mask_63,flow_38,flow_76 | 叠加 | 网格 |  | 是 |
| static_offset/rotation_y/adjust (1)/bg01 (1) | 0 | 2 | 2 | 0 | 100/秒 t0×0 | 1 | #0d011c/23% |  |  | star_02 | AlphaBlend | 朝镜头 |  | 是 |
| static_offset/rotation_y/adjust (1)/star (1) | 0 | 2.5–1.5 | 0.1–0.3 | 0.3–0.5 | 4/秒 | 1000 | #ffffff/52% | 是 | 是 | star_164 | 透明 | 朝镜头 |  | 是 |

#### `typhon_skill_02_buff_02`（收尾 ?s，循环 否）

| 层 | 延迟 | 寿命 | 尺寸 | 速度 | 发射 | 上限 | 起始色 | 变色 | 变大 | 贴图 | 混合 | 渲染 | 拖尾 | 循环 |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| static_offset/rotation_y | 0 | 25 | 1 | 0 | - | 1 | #ffffff/100% |  |  | - | 透明 | 朝镜头 |  | 是 |
| static_offset/rotation_y/adjust (1) | 0 | 25 | 1 | 0 | - | 1 | #ffffff/100% |  |  | - | 透明 | 朝镜头 |  | 是 |
| static_offset/rotation_y/adjust (1)/fg01 (1) | 0 | 2 | 2 | 0 | 100/秒 t0×0 | 1 | #5d4b8a/11% |  |  | star_02 | Additive | 朝镜头 |  | 是 |
| static_offset/rotation_y/adjust (1)/back01 | 0 | 2 | 1.3 | 0 | 100/秒 | 1 | #ffffff/100% | 是 |  | mask_23,flow_69,fire_58 | 透明 | 网格 |  | 是 |
| static_offset/rotation_y/adjust (1)/front | 0 | 2 | 0.5 | 0 | 100/秒 | 1 | #ffffff/100% | 是 |  | mask_63,flow_38,flow_76 | 叠加 | 网格 |  | 是 |
| static_offset/rotation_y/adjust (1)/bg01 (1) | 0 | 2 | 2 | 0 | 100/秒 t0×0 | 1 | #0d011c/23% |  |  | star_02 | AlphaBlend | 朝镜头 |  | 是 |
| static_offset/rotation_y/adjust (1)/star (1) | 0 | 2.5–1.5 | 0.1–0.3 | 0.3–0.5 | 4/秒 | 1000 | #ffffff/52% | 是 | 是 | star_164 | 透明 | 朝镜头 |  | 是 |

#### `typhon_skill_02_hit`（收尾 0.5s，循环 否）

| 层 | 延迟 | 寿命 | 尺寸 | 速度 | 发射 | 上限 | 起始色 | 变色 | 变大 | 贴图 | 混合 | 渲染 | 拖尾 | 循环 |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| static_offset/rotation_y | 0 | 1 | 1 | 0 | - | 1 | #ffffff/100% |  |  | - | 透明 | 朝镜头 |  |  |
| static_offset/rotation_y/fg01 (4) | 0 | 0.2 | 0.8 | 0 | t0×1 | 1 | #b970d3/23% | 是 | 是 | star_02 | Additive | 朝镜头 |  |  |
| static_offset/rotation_y/hit01 | 0 | 0.4 | 1.3 | 0 | t0×1 | 1 | #ffffff/100% | 是 | 是 | star_144 | 透明 | 朝镜头 |  |  |
| static_offset/rotation_y/hit02 | 0 | 0.3 | 1 | 0 | t0×1 | 1 | #ffffff/100% | 是 | 是 | star_05 | 透明 | 朝镜头 |  |  |
| static_offset/rotation_y/spike01 (4) | 0.03 | 0.33–0.11 | 0.3–0.6 | 1–2 | t0×4 | 4 | #868686/100% | 是 | 是 | mask_15_C 1,typhon_spike | Dissolve AB (VertexColor Major) | 拉伸 |  |  |
| static_offset/rotation_y/bg01 (4) | 0 | 0.5 | 0.8 | 0 | t0×1 | 1 | #16052b/23% | 是 | 是 | star_02 | AlphaBlend | 朝镜头 |  |  |
| static_offset/rotation_y/Sparks | 0.03 | 1–2 | 0.2–0.4 | 5–10 | t0×4 | 4 | #ffffff/58% | 是 | 是 | star_164 | 透明 | 朝镜头 |  |  |
| static_offset/rotation_y/Sparks_ab | 0.03 | 0.3–0.7 | 0.2–0.6 | 2–6 | t0×5 | 5 | #ffffff/100% | 是 | 是 | star_164 | 透明 | 朝镜头 |  |  |

#### `typhon_skill_02_start`（收尾 ?s，循环 否）

| 层 | 延迟 | 寿命 | 尺寸 | 速度 | 发射 | 上限 | 起始色 | 变色 | 变大 | 贴图 | 混合 | 渲染 | 拖尾 | 循环 |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| static_offset/rotation_y | 0 | 1 | 1 | 0 | - | 1 | #ffffff/100% |  |  | - | 透明 | 朝镜头 |  |  |
| static_offset/rotation_y/adjust | 0 | 1 | 1 | 0 | - | 1 | #ffffff/100% |  |  | - | 透明 | 朝镜头 |  |  |
| static_offset/rotation_y/adjust/fg01 (4) | 0 | 0.2 | 1 | 0 | t0×1 | 1 | #b970d3/29% | 是 | 是 | star_02 | Additive | 朝镜头 |  |  |
| static_offset/rotation_y/adjust/Ring01 (2) | 0.03 | 0.3 | 0.5 | 0 | t0×1 | 1 | #ffffff/70% | 是 | 是 | flow_102,trail_145 | 叠加 | 网格 |  |  |
| static_offset/rotation_y/adjust/Fire (1) | 0.03 | 0.3 | 0.4 | 0 | t0×1 | 1 | #ffffff/100% | 是 | 是 | star_29 | Additive | 朝镜头 |  |  |
| static_offset/rotation_y/adjust/ci | 0.03 | 0.3 | 0.1–0.3 | 3 | t0×2 | 1000 | #818181/100% | 是 | 是 | trail_08 | AlphaBlend | 拉伸 |  |  |
| static_offset/rotation_y/adjust/suduxian (3) | 0 | 0.2–0.4 | 0.7–0.2 | 0–0 | t0×3 t0.02×3 | 1000 | #ffffff/52% | 是 | 是 | trail_08 | 透明 | 拉伸 |  |  |
| static_offset/rotation_y/adjust/spike (1) | 0 | 0.2–0.33 | 0.4–0.2 | 曲线×10 | t0×5 | 5 | #e8aaff/100% | 是 | 是 | mask_15_C 1,typhon_spike | Dissolve Add (VertexColor Major) | 拉伸 |  |  |
| static_offset/rotation_y/adjust/bg01 (4) | 0 | 0.4 | 1 | 0 | t0×1 | 1 | #16052b/23% | 是 | 是 | star_02 | AlphaBlend | 朝镜头 |  |  |

#### `typhon_skill_02_trail`（收尾 0.0s，循环 否）

| 层 | 延迟 | 寿命 | 尺寸 | 速度 | 发射 | 上限 | 起始色 | 变色 | 变大 | 贴图 | 混合 | 渲染 | 拖尾 | 循环 |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| static_offset/fixed/01/Trail_bullet | - | 0.09s | - | - | 拖尾带 | - | #c8c8c8/100% |  |  | typhon_arrowhead02 | AlphaBlend | 拖尾带 | 是 |  |
| static_offset/fixed/01/Trail_arrowbg | - | 0.05s | - | - | 拖尾带 | - | #625686/100% |  |  | mask_15_C,typhon_arrowhead01 | Dissolve Add | 拖尾带 | 是 |  |
| static_offset/fixed/01/Trail_arrowglow | - | 0.05s | - | - | 拖尾带 | - | #cab9ff/54% |  |  | mask_15_C 1,typhon_mask | Dissolve Add | 拖尾带 | 是 |  |
| static_offset/fixed/01/Trail_bg | - | 0.2s | - | - | 拖尾带 | - | #616161/68% |  |  | mask_75,trail_24_103_angel | 叠加 | 拖尾带 | 是 |  |
| static_offset/fixed/01/Trail | - | 0.33s | - | - | 拖尾带 | - | #ffffff/100% |  |  | mask_67,trail_126_1 | 透明 | 拖尾带 | 是 |  |
| static_offset/fixed/01/Trail_add_02 | - | 0.26s | - | - | 拖尾带 | - | #ffffff/100% |  |  | mask_67,typhon_bow01 | 叠加 | 拖尾带 | 是 |  |
| static_offset/fixed/01/star | 0.3 | 0.5–1.3 | 0.15–0.35 | -1–-0.1 | 2/单位距离 | 1000 | #ffffff/52% | 是 | 是 | star_164 | 透明 | 朝镜头 |  | 是 |
| static_offset/fixed/01/Trail_add_01 | - | 0.26s | - | - | 拖尾带 | - | #ffffff/100% |  |  | mask_67,typhon_bow01 | 叠加 | 拖尾带 | 是 |  |

#### `typhon_skill_03_buff_01`（收尾 ?s，循环 否）

| 层 | 延迟 | 寿命 | 尺寸 | 速度 | 发射 | 上限 | 起始色 | 变色 | 变大 | 贴图 | 混合 | 渲染 | 拖尾 | 循环 |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| static_offset/rotation_y | 0 | 1 | 1 | 0 | - | 1 | #ffffff/100% |  |  | - | 透明 | 朝镜头 |  | 是 |
| static_offset/rotation_y/fg01 | 0 | 2 | 1.5 | 0 | 100/秒 t0×0 | 1 | #5a4b8a/11% |  |  | star_02 | Additive | 朝镜头 |  | 是 |
| static_offset/rotation_y/flow | 0 | 2 | 0.6 | 0 | 100/秒 | 1 | #643fc3/100% | 是 |  | mask_30,flow_75,flow_68 | 叠加 | 网格 |  | 是 |
| static_offset/rotation_y/lens_01 | 0 | 1.5 | 0.32–0.32 | 0 | 1/秒 | 1000 | #3900b0/100% | 是 | 是 | ray_84 | Additive | 拉伸 |  | 是 |
| static_offset/rotation_y/lens_02 | 0 | 1.5 | 0.32–0.32 | 0 | 1/秒 | 1000 | #3900b0/100% | 是 | 是 | ray_84 | Additive | 拉伸 |  | 是 |
| static_offset/rotation_y/front | 0 | 2 | 0.8 | 0 | 100/秒 | 1 | #ffffff/100% | 是 |  | flow_57_103_angel,flow_69,typhon_smoke01 | 透明 | 网格 |  | 是 |
| static_offset/rotation_y/back | 0 | 2 | 1.3 | 0 | 100/秒 | 1 | #ffffff/100% | 是 |  | mask_67,flow_69,typhon_smoke01 | 透明 | 网格 |  | 是 |
| static_offset/rotation_y/star_black | 0 | 1–2 | 0.1–0.4 | -3–-1 | 5/秒 | 1000 | #ffffff/52% | 是 | 是 | star_56 | AlphaBlend | 朝镜头 |  | 是 |
| static_offset/rotation_y/bg01 | 0 | 2 | 1.45 | 0 | 100/秒 t0×0 | 1 | #0d011c/23% |  |  | star_02 | AlphaBlend | 朝镜头 |  | 是 |
| static_offset/rotation_y/flow02 | 0 | 2 | 0.6 | 0 | 100/秒 | 1 | #643fc3/100% | 是 |  | mask_30,flow_75,flow_68 | 叠加 | 网格 |  | 是 |

#### `typhon_skill_03_buff_02`（收尾 ?s，循环 否）

| 层 | 延迟 | 寿命 | 尺寸 | 速度 | 发射 | 上限 | 起始色 | 变色 | 变大 | 贴图 | 混合 | 渲染 | 拖尾 | 循环 |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| static_offset/fixed | 0 | 1 | 1 | 0 | - | 1 | #ffffff/100% |  |  | - | 透明 | 朝镜头 |  |  |
| static_offset/fixed/weapon01 | 0 | 3 | 0.69 | 0 | 100/秒 | 1 | #a872f7/70% | 是 |  | typhonmask02,flow_102 | 叠加 | 朝镜头 |  | 是 |
| static_offset/fixed/weapon02 | 0 | 3 | 0.69 | 0 | 100/秒 | 1 | #a872f7/70% | 是 |  | typhonmask02,flow_102 | 叠加 | 朝镜头 |  | 是 |

#### `typhon_skill_03_hit_01`（收尾 0.0s，循环 否）

| 层 | 延迟 | 寿命 | 尺寸 | 速度 | 发射 | 上限 | 起始色 | 变色 | 变大 | 贴图 | 混合 | 渲染 | 拖尾 | 循环 |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| static_offset/fixed/star (1) | 0.3 | 1.6–0.6 | 0.1–0.4 | -1–-0.1 | 2/单位距离 | 1000 | #ffffff/52% | 是 | 是 | star_56 | AlphaBlend | 朝镜头 |  |  |
| static_offset/fixed/arrowup (1) | 0.3 | 0.3–0.7 | 0.16–0.3 | 2–6 | 0.8/单位距离 | 1000 | #e09bff/52% | 是 | 是 | typhon_arrowup | 透明 | 拉伸 |  |  |
| static_offset/fixed/adjust/bullet (1) | - | - | - | - | 网格 | - | #c8c8c8/100% |  |  | typhon_arrowhead02 | AlphaBlend | 网格 |  |  |
| static_offset/fixed/adjust/glow01 (1) | - | - | - | - | 网格 | - | #4f3986/33% |  |  | mask_64_2,typhon_mask | Dissolve Add | 网格 |  |  |
| static_offset/fixed/adjust/arrowhead (1) | - | - | - | - | 网格 | - | #ffffff/100% |  |  | mask_15_C,typhon_arrowhead01 | Dissolve AB | 网格 |  |  |
| static_offset/fixed/adjust/Trail_add (1) | - | 0.3s | - | - | 拖尾带 | - | #ffffff/100% |  |  | mask_15_C,trail_146 | 叠加 | 拖尾带 | 是 |  |
| static_offset/fixed/adjust/Trail_ab | - | 0.35s | - | - | 拖尾带 | - | #ffffff/100% |  |  | mask_67,typhon_trail169 | 透明 | 拖尾带 | 是 |  |
| static_offset/fixed/adjust/Trail_dark | - | 0.37s | - | - | 拖尾带 | - | #ffffff/100% |  |  | mask_67,typhon_trail02 | 透明 | 拖尾带 | 是 |  |
| static_offset/fixed/adjust/trail_base | - | 0.35s | - | - | 拖尾带 | - | #ffffff/100% |  |  | mask_67,typhon_trail02 | 透明 | 拖尾带 | 是 |  |
| static_offset/fixed/adjust/Trail_bg01 (1) | - | 0.4s | - | - | 拖尾带 | - | #ffffff/100% |  |  | mask_67,trail_94 | 透明 | 拖尾带 | 是 |  |

#### `typhon_skill_03_hit_02`（收尾 ?s，循环 否）

| 层 | 延迟 | 寿命 | 尺寸 | 速度 | 发射 | 上限 | 起始色 | 变色 | 变大 | 贴图 | 混合 | 渲染 | 拖尾 | 循环 |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| static_offset/rotation_y | 0 | 1 | 1 | 0 | - | 1 | #ffffff/100% |  |  | - | 透明 | 朝镜头 |  |  |
| static_offset/rotation_y/fg01 (3) | 0 | 0.2 | 1.4 | 0 | t0×1 | 1 | #b970d3/31% | 是 | 是 | star_02 | Additive | 朝镜头 |  |  |
| static_offset/rotation_y/hit01 (3) | 0 | 0.3 | 2 | 0 | t0×1 | 1 | #ffffff/100% | 是 | 是 | star_164 | 透明 | 朝镜头 |  |  |
| static_offset/rotation_y/hit02 | 0.03 | 0.3 | 1.4 | 0 | t0×1 | 1 | #ffffff/100% | 是 | 是 | star_05 | 透明 | 朝镜头 |  |  |
| static_offset/rotation_y/spike01 (3) | 0.05 | 0.5–0.3 | 0.7–0.4 | 1–2 | t0×7 | 6 | #868686/100% | 是 | 是 | mask_15_C 1,typhon_spike | Dissolve AB (VertexColor Major) | 拉伸 |  |  |
| static_offset/rotation_y/bg01 (3) | 0 | 0.6 | 1.6 | 0 | t0×1 | 1 | #16052b/23% | 是 | 是 | star_02 | AlphaBlend | 朝镜头 |  |  |
| static_offset/rotation_y/Sparks_black | 0 | 0.3–0.5 | 0.4–0.2 | 3–8 | t0×6 | 13 | #000000/100% | 是 | 是 | star_06 | 透明 | 拉伸 |  |  |
| static_offset/rotation_y/Sparks_add | 0.05 | 0.5–1 | 0.05–0.25 | 10–15 | t0×8 | 8 | #c595ff/100% | 是 | 是 | star_164 | 透明 | 朝镜头 |  |  |

#### `typhon_skill_03_mark_01`（收尾 0.5s，循环 是）

| 层 | 延迟 | 寿命 | 尺寸 | 速度 | 发射 | 上限 | 起始色 | 变色 | 变大 | 贴图 | 混合 | 渲染 | 拖尾 | 循环 |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| static_offset/fixed | 0 | 1 | 1 | 0 | - | 1 | #ffffff/100% |  |  | - | 透明 | 朝镜头 |  | 是 |
| static_offset/fixed/01 | 0 | 2 | 1 | 0 | 100/秒 | 1 | #ffffff/47% |  | 是 | typhon_mark | 透明 | 朝镜头 |  | 是 |
| static_offset/fixed/bg01 | 0 | 2 | 1 | 0 | 100/秒 | 1 | #5c3cae/19% |  | 是 | star_02 | AlphaBlend | 朝镜头 |  | 是 |

#### `typhon_skill_03_mark_02`（收尾 0.5s，循环 是）

| 层 | 延迟 | 寿命 | 尺寸 | 速度 | 发射 | 上限 | 起始色 | 变色 | 变大 | 贴图 | 混合 | 渲染 | 拖尾 | 循环 |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| static_offset/fixed | 0 | 1 | 1 | 0 | - | 1 | #ffffff/100% |  |  | - | 透明 | 朝镜头 |  | 是 |
| static_offset/fixed/sting01 | 0 | 1.6 | 0.8 | 0 | 100/秒 | 1 | #67428e/86% | 是 |  | trail_191 | 透明 | 朝镜头 |  | 是 |
| static_offset/fixed/sting02 | 0 | 1.6 | 0.8 | 0 | 100/秒 | 1 | #67428e/86% | 是 |  | trail_191 | 透明 | 朝镜头 |  | 是 |
| static_offset/fixed/sting03 | 0 | 1.6 | 0.8 | 0 | 100/秒 | 1 | #67428e/86% | 是 |  | trail_191 | 透明 | 朝镜头 |  | 是 |
| static_offset/fixed/sting04 | 0 | 1.6 | 0.8 | 0 | 100/秒 | 1 | #67428e/86% | 是 |  | trail_191 | 透明 | 朝镜头 |  | 是 |
| static_offset/fixed/ring01 | 0 | 2 | 0.15 | 0 | 100/秒 | 1 | #ffffff/100% | 是 |  | flow_102 | 透明 | 网格 |  | 是 |
| static_offset/fixed/ring02 | 0 | 2 | 0.15 | 0 | 100/秒 | 1 | #ffffff/100% | 是 |  | flow_102 | 透明 | 网格 |  | 是 |

#### `typhon_skill_03_start_01`（收尾 ?s，循环 否）

| 层 | 延迟 | 寿命 | 尺寸 | 速度 | 发射 | 上限 | 起始色 | 变色 | 变大 | 贴图 | 混合 | 渲染 | 拖尾 | 循环 |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| static_offset/fixed | 0 | 1 | 1 | 0 | - | 1 | #ffffff/100% |  |  | - | 透明 | 朝镜头 |  |  |
| static_offset/fixed/star (1) | 0.3 | 0.5–1.3 | 0.25–0.05 | 0.1–-0.1 | 8/秒 | 1000 | #ffffff/52% | 是 | 是 | star_164 | 透明 | 朝镜头 |  | 是 |
| static_offset/fixed/bow01 | 0 | 2 | 1 | 0 | 100/秒 | 1 | #ffffff/100% | 是 |  | mask_15_C 1,typhon_bow01 | Dissolve AB | 网格 |  | 是 |
| static_offset/fixed/bow02 | 0 | 2 | 1 | 0 | 100/秒 | 1 | #ffffff/100% | 是 |  | mask_15_C 1,typhon_bow01 | Dissolve AB | 网格 |  | 是 |

#### `typhon_skill_03_start_02`（收尾 ?s，循环 否）

| 层 | 延迟 | 寿命 | 尺寸 | 速度 | 发射 | 上限 | 起始色 | 变色 | 变大 | 贴图 | 混合 | 渲染 | 拖尾 | 循环 |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| static_offset/fixed | 0 | 1 | 1 | 0 | - | 1 | #ffffff/100% |  |  | - | 透明 | 朝镜头 |  | 是 |
| static_offset/fixed/star | 0 | 1.5 | 1.5 | 0 | 100/秒 t0×0 | 1 | #7b50e8/100% | 是 | 是 | star_57 | 透明 | 朝镜头 |  | 是 |
| static_offset/fixed/huan (2) | 0 | 0.9 | 3.5 | 0 | 6/秒 | 1000 | #ffffff/47% | 是 | 是 | ray_57 | 透明 | 朝镜头 |  | 是 |
| static_offset/fixed/bg01 (1) | 0 | 1.5 | 2 | 0 | 100/秒 t0×1 | 1 | #180325/31% | 是 |  | star_02 | AlphaBlend | 朝镜头 |  | 是 |
| static_offset/fixed/sparks (1) | 0 | 0.1–0.3 | 0.08–0.22 | -2 | 曲线×40/秒 | 15 | #ffffff/100% | 是 | 是 | trail_08 | 透明 | 拉伸 |  | 是 |
| static_offset/fixed/star02 | 0 | 1.5 | 2.2 | 0 | 100/秒 t0×1 | 1 | #7b50e8/100% | 是 | 是 | star_144 | 透明 | 朝镜头 |  | 是 |

#### `typhon_skill_03_start_03`（收尾 ?s，循环 否）

| 层 | 延迟 | 寿命 | 尺寸 | 速度 | 发射 | 上限 | 起始色 | 变色 | 变大 | 贴图 | 混合 | 渲染 | 拖尾 | 循环 |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| static_offset/fixed | 0 | 1 | 1 | 0 | - | 1 | #ffffff/100% |  |  | - | 透明 | 朝镜头 |  |  |
| static_offset/fixed/adjust (1) | 0 | 1 | 1 | 0 | - | 1 | #ffffff/100% |  |  | - | 透明 | 朝镜头 |  |  |
| static_offset/fixed/adjust (1)/fg01 (4) | 0 | 0.2 | 2 | 0 | t0×1 | 1 | #b970d3/47% | 是 | 是 | star_02 | Additive | 朝镜头 |  |  |
| static_offset/fixed/adjust (1)/Ring01 (2) | 0.03 | 0.4 | 0.85 | 0 | t0×1 | 1 | #ffffff/70% | 是 | 是 | flow_102,trail_145 | 叠加 | 网格 |  |  |
| static_offset/fixed/adjust (1)/Fire (1) | 0.03 | 0.3 | 1.6 | 0 | t0×1 | 1 | #ffffff/100% | 是 | 是 | star_29 | Additive | 朝镜头 |  |  |
| static_offset/fixed/adjust (1)/ci | 0.03 | 0.3 | 0.1–0.3 | 3 | t0×2 | 1000 | #818181/100% | 是 | 是 | trail_08 | AlphaBlend | 拉伸 |  |  |
| static_offset/fixed/adjust (1)/suduxian (3) | 0 | 0.3–0.7 | 0.7–0.2 | 0–0 | t0×4 t0.02×4 | 1000 | #ffffff/52% | 是 | 是 | trail_08 | 透明 | 拉伸 |  |  |
| static_offset/fixed/adjust (1)/spike (1) | 0 | 0–0.33 | 0.7–0.3 | 曲线×10 | t0×5 | 5 | #e8aaff/100% | 是 | 是 | mask_15_C 1,typhon_spike | Dissolve Add (VertexColor Major) | 拉伸 |  |  |
| static_offset/fixed/adjust (1)/airflow01 | 0 | 0.35 | 1.5 | 0 | t0×1 | 1 | #ffffff/100% | 是 |  | mask_54,flow_13_2 | 叠加 | 网格 |  |  |
| static_offset/fixed/adjust (1)/airflow02 | 0 | 0.3 | 1.2 | 0 | t0×1 | 1 | #ffffff/100% | 是 |  | mask_54,flow_13_2 | 叠加 | 网格 |  |  |
| static_offset/fixed/adjust (1)/bg01 (4) | 0 | 0.6 | 2 | 0 | t0×1 | 1 | #16052b/29% | 是 | 是 | star_02 | AlphaBlend | 朝镜头 |  |  |
| static_offset/fixed/adjust (1)/airflow03 | 0 | 0.35 | 1.5 | 0 | t0×1 | 1 | #ffffff/100% | 是 |  | mask_54,flow_13_2 | 叠加 | 网格 |  |  |
| static_offset/fixed/adjust (1)/airflow04 | 0 | 0.3 | 1.2 | 0.1 | t0×1 | 1 | #ffffff/100% | 是 |  | mask_54,flow_13_2 | 叠加 | 网格 |  |  |

#### `typhon_skill_03_start_04`（收尾 ?s，循环 否）

| 层 | 延迟 | 寿命 | 尺寸 | 速度 | 发射 | 上限 | 起始色 | 变色 | 变大 | 贴图 | 混合 | 渲染 | 拖尾 | 循环 |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| static_offset/fixed/adjust/airstream | - | - | - | - | 网格 | - | #959595/100% |  |  | mask_15_C 1,mask_99,typhon_arrowhead | 叠加 | 网格 |  |  |
| static_offset/fixed/adjust/bullet | - | - | - | - | 网格 | - | #c8c8c8/100% |  |  | typhon_arrowhead02 | AlphaBlend | 网格 |  |  |
| static_offset/fixed/adjust/glow01 | - | - | - | - | 网格 | - | #4f3986/33% |  |  | mask_64_2,typhon_mask | Dissolve Add | 网格 |  |  |
| static_offset/fixed/adjust/arrowhead | - | - | - | - | 网格 | - | #ffffff/100% |  |  | mask_15_C,typhon_arrowhead01 | Dissolve AB | 网格 |  |  |
| static_offset/fixed/adjust/Trail_add | - | 0.5s | - | - | 拖尾带 | - | #ffffff/100% |  |  | mask_15_C,trail_146 | 叠加 | 拖尾带 | 是 |  |
| static_offset/fixed/adjust/Trail (1) | - | 0.4s | - | - | 拖尾带 | - | #ffffff/100% |  |  | mask_67,typhon_trail169 | 透明 | 拖尾带 | 是 |  |
| static_offset/fixed/adjust/Trail (2) | - | 0.4s | - | - | 拖尾带 | - | #ffffff/100% |  |  | mask_67,trail_166 | 透明 | 拖尾带 | 是 |  |
| static_offset/fixed/adjust/Trail_bg01 | - | 0.5s | - | - | 拖尾带 | - | #ffffff/100% |  |  | mask_67,trail_94 | 透明 | 拖尾带 | 是 |  |
| static_offset/fixed/adjust/star | 0.3 | 0.6–1.6 | 0.1–0.4 | -1–-0.1 | 2/单位距离 | 1000 | #ffffff/52% | 是 | 是 | star_56 | AlphaBlend | 朝镜头 |  |  |
| static_offset/fixed/adjust/arrowup | 0.3 | 0.3–0.6 | 0.2–0.4 | 2–5 | 1/单位距离 | 1000 | #e09bff/52% | 是 | 是 | typhon_arrowup | 透明 | 拉伸 |  |  |

#### `typhon_skill_03_start_05`（收尾 ?s，循环 否）

| 层 | 延迟 | 寿命 | 尺寸 | 速度 | 发射 | 上限 | 起始色 | 变色 | 变大 | 贴图 | 混合 | 渲染 | 拖尾 | 循环 |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| static_offset/fixed | 0 | 1 | 1 | 0 | - | 1 | #ffffff/100% |  |  | - | 透明 | 朝镜头 |  | 是 |
| static_offset/fixed/star | 0 | 1.5 | 1.5 | 0 | 100/秒 t0×0 | 1 | #7b50e8/100% | 是 | 是 | star_57 | 透明 | 朝镜头 |  | 是 |
| static_offset/fixed/huan (2) | 0 | 0.9 | 3.5 | 0 | 6/秒 | 1000 | #ffffff/47% | 是 | 是 | ray_57 | 透明 | 朝镜头 |  | 是 |
| static_offset/fixed/bg01 (1) | 0 | 1.5 | 2 | 0 | 100/秒 t0×1 | 1 | #180325/31% | 是 |  | star_02 | AlphaBlend | 朝镜头 |  | 是 |
| static_offset/fixed/sparks (1) | 0 | 0.1–0.3 | 0.08–0.22 | -2 | 曲线×40/秒 | 15 | #ffffff/100% | 是 | 是 | trail_08 | 透明 | 拉伸 |  | 是 |
| static_offset/fixed/star02 | 0 | 1.5 | 2.2 | 0 | 100/秒 t0×1 | 1 | #7b50e8/100% | 是 | 是 | star_144 | 透明 | 朝镜头 |  | 是 |
