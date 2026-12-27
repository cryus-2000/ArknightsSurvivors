# 399 萨米主题敌人 / Boss 原作素材清单与像素帧条（11-19 / 11-20）

（原编号 392，与萨米设计稿 `docs/392_sami_enemies_numbers_1119.md` 撞号，11-20 改 399。）

**状态：记录。** §1–§4 是 11-19 的素材收集，§5 是 11-20 的像素帧条。 萨米样例（docs/390、391，分支 `claude/upbeat-montalcini-b732a9`）的敌人与 Boss 原作素材**收集**，对应 docs/391 的 T-A3。11-19 用户批准敌人和 Boss 也用原作 Spine 直转像素进包（memory `spine-direct-ok`）。这一步**只收集、不转换**：素材全在主工作区 `build/`（不进 git、不进包），帧条转换是 T-A4 / T-A5。

## 1. 怎么拉的

- 原作 id 来自解包数据 `enemy_handbook_table.json`（Kengxxiao/ArknightsGameData，`build/prts_ref/_raw/_gamedata/`），按中文名对上 docs/391 §2–§4 的名单。
- **Spine**：torappu 敌人路径是 `https://torappu.prts.wiki/assets/enemy_spine/<敌人 id>/<敌人 id>.{skel,atlas,png}`，没有皮肤 / 正面子目录（与干员 `char_spine/<id>/defaultskin/front/` 不同；11-19 试出）。已登记进 `tools/prts_spine.py` 的 `ENEMY` 表，键名 `sami_*`：
  ```bash
  python tools/prts_spine.py sami_shell sami_caster sami_drone sami_warrior sami_vinebox sami_blade sami_blade2 sami_will snslime_a snow_icebreaker
  ```
  每个对象出 `build/prts_ref/<键名>/`：idle ×4、move ×4（有移动轨时）、attack ×3、skill ×3（有技能轨时）、death ×3 参照帧（1000 画布透明底），`<键名>_sheet.png` 拼图与 `<键名>_info.json`（全部动画轨的时长和事件）。`prts_spine.py` 这次新增了 move / death 两组参照帧，对干员也生效。不开 Godot，用 node + spine-ts 渲染。
- **图鉴头像**：`https://torappu.prts.wiki/assets/enemy_icon/<敌人 id>.png`（158×158）→ `build/prts_ref/sami_ref/icons/`。原作敌人没有单独的立绘，图鉴里用的就是这张头像。
- **界面 / 地图配色参考**：PRTS 主题页「探索者的银凇止境」的主题图（1560×500）、图标、活动名称图，以及页面里的 4 张剧情 CG（`Avg_pic_rogue_3_31/32/33/35`，1600×900）→ `build/prts_ref/sami_ref/ui/`。PRTS 关卡页（巍峨银凇等）没有地图截图（只有占位图），地图配色只能参照 CG 和区域色。
- **参照拼图**：`build/prts_ref/sami_ref/make_sheets.py` → `build/prts_ref/sami_ref/sheets/`：每个对象一张 `<键名>_ref.png`（各动作一帧 + 图鉴头像 + 体型），`sami_scale_overview.png`（各对象待机按干员同比例并排），`sami_ui_palette_ref.png`（主题图 + CG + PRTS 区域色）；`build/prts_ref/sami_ref/manifest.json` 是下表的机器可读版。

## 2. 清单

「体型」：待机首帧在 Spine 坐标里的宽 × 高；「按干员同比例 @2x」= × 0.17（新干员 Spine → @2x 像素的平均尺度，docs/365 §11 的 0.154–0.188），只是比大小用，转换时按 docs/391 §2.9 / §3.6 / §4.7 的目标尺寸再定。

| 对象 | 本作定位 | 原作 id | 键名 | 动画轨（秒） | 体型（Spine） | 按干员同比例 @2x |
|---|---|---|---|---|---|---|
| 染污躯壳 | 普通 · 主力杂兵 | `enemy_2043_smsbr` | `sami_shell` | Idle 1.0、Move 2.0、Run 0.67、Attack 1.17、Die 1.0 | 361 × 370 | 61 × 63 |
| 坍缩构造体 | 普通 · 飞行 | `enemy_2045_smdrn` | `sami_drone` | Idle / Move / Attack 均 0（单帧姿势）、Die 0.5 | 304 × 127 | 52 × 22 |
| 歪曲施法者 | 普通 · 远程 | `enemy_2044_smwiz` | `sami_caster` | Idle 2.0、Move 2.0、Run 0.67、Attack 1.67、Die 1.0 | 246 × 384 | 42 × 65 |
| 冰爆源石虫·α | 普通 · 借用 | `enemy_1067_snslime_2` | `snslime_a` | Idle 1.0、Move 1.0、Attack 2.5、Die 1.0 | 350 × 231 | 60 × 39 |
| 木裂战士 | 精英 | `enemy_2046_smwar` | `sami_warrior` | Idle 1.67、Move 0.8、Attack_A 1.0、Attack_B 1.0、Die 0.67 | 497 × 446 | 84 × 76 |
| 雪怪小队破冰者 | 精英 · 借用（用户 11-19 加） | `enemy_1069_icebrk_2` | `snow_icebreaker` | Idle 2.0、Move 1.2、Attack 3.0、Die 1.0 | 466 × 349 | 79 × 59 |
| 巨壳藤蔓 | 稀有 · 宝箱拟态 | `enemy_2059_smbox` | `sami_vinebox` | Idle 2.0（宝箱态）、Start 1.1（起身）、Move 1.33、Attack 1.0、Die 1.0 | 337 × 270 | 57 × 46 |
| “邪魔的利刃” | 中期 Boss 3:30 | `enemy_2048_smgrd` | `sami_blade` | Idle 2.0、Move 1.33、Attack 2.17、Combat 1.83、Die 1.0 | 425 × 463 | 72 × 79 |
| “邪魔的利刃”，游荡者 | 中期 Boss 7:00 | `enemy_2049_smgrd2` | `sami_blade2` | 同上（骨架与利刃相同，贴图另一份） | 425 × 463 | 72 × 79 |
| “萨米的意志” | 最终 Boss | `enemy_2054_smdeer` | `sami_will` | Idle 4.0、Attack 3.0（冰凌）、Skill_01_Begin 3.0 / Loop 2.0 / End 0.67（自然涌动）、Skill_02 2.67（叹息）、Die 1.1 | 1425 × 1188 | 242 × 202 |
| 积雪银凇 | 意志关场景装置 | `enemy_2047_smtree` | `sami_tree` | — | — | — |
| 国度 | 地形（中期 Boss / 坍缩范式） | — | — | — | — | — |

## 3. 拿不到 / 要注意的

1. **积雪银凇没有 Spine**：`enemy_spine/enemy_2047_smtree/` 下的 .skel 返回 404（11-19），已登记在 `ENEMY` 表里（`sami_tree`），只拿到图鉴头像 `icons/enemy_2047_smtree.png`。它在原作是不动的装置，可能只有静态图；转换时按头像和关卡 CG 画，或再找 `trap_` / 关卡装置资源。
2. **国度没有对应模型**：原作是地块上的效果（我方攻速 −50），不是单位，没有 Spine / 头像；做地形时按 docs/390 §6、§9 的描述画。
3. **坍缩构造体渲染不对**：本地渲染出来是一团暗紫色剪影，跟图鉴头像（黑核 + 白色光晕的「黑洞」）对不上。它的动画轨时长都是 0（单帧姿势），光晕大概靠加色 / 屏幕混合或程序特效；转换时要么补混合模式，要么光晕交给特效、本体按头像画。
4. **雪怪小队破冰者**同族还有「雪怪小队凿冰人」`enemy_1069_icebrk`（精英，图鉴 Y6），没拉。
5. **萨米的意志有另一个 id** `enemy_9033_acdeer`（同名，图鉴编号同为 SAM，推测是别的活动用的版本），这次只拉了 `enemy_2054_smdeer`（ro3 Boss 关用的那个，docs/390）。
6. 积雪银凇、国度以外的场景物件（族树、冰岩、萨米石墙等，docs/390 §9）原作里是关卡地图贴图，不是单独资源，这次没收集。

## 4. 文件

- `tools/prts_spine.py`：`ENEMY` 表（敌人 torappu 路径）、`OPS` 补中文名、参照帧加 move / death。
- 素材（主工作区 `build/`，不进 git）：`prts_ref/_raw/sami_*`、`snslime_a`（skel / atlas / png）、`prts_ref/<键名>/`（参照帧与 info）、`prts_ref/sami_ref/{icons,ui,sheets,manifest.json,make_sheets.py}`、`prts_ref/_raw/_gamedata/enemy_handbook_table.json`。

## 5. 像素帧条（11-20）

用户 11-20 要求把这批做成游戏里能直接用的像素帧条（11-19 已批准 PRTS Spine 直转像素进包，扩到敌人和 Boss，memory `spine-direct-ok`）。名单与本作 id 按 docs/392（萨米设计稿）§1、§6.9。坍缩体 / 撑持体不是单独的模型（撑持体 = 普通坍缩体加一层状态，docs/392 §4），不另出帧条；积雪银凇没有 Spine、国度没有模型，这次不做。

### 5.1 怎么出的

- `tools/spine_px_enemy.py`：按表写 `tools/spine_run_trial/cfg/sami_<id>{.src,,_px}.json`，借 `tools/spine_px.py` 整条流程（逐附件渲染 → 64 色调色板（意志 96 色）→ 清理 → 描边，同干员 B 方案 docs/365），再按全部动作的并集包围盒裁成紧框。无腿配置：地线 = 待机首帧最低点（同令的召唤物）。
- **命名与目录**照水月敌人（docs/189 §2）：`game/art/enemies/sami/e_sami_<id>@2x.png`（待机）、`e_sami_<id>_<动作>@2x.png`；Boss（利刃、游荡者、意志）另有 1 倍 `e_sami_<id>[_<动作>].png`（同 `install_enemy_redraw.BOSS_1X`：Boss 登场画面读 1 倍）。普通怪只进 @2x。前缀 `e_sami_` 是为了不跟水月键名撞（`asset_paths` 按第一段归到 `enemies/sami/`）。`.import` 由 Godot 生成，参数跟水月敌人一致（`fix_alpha_border=false`）。
- **帧数**照水月同档：普通 4 / 4 / 6 / 6 + 受击 1，精英 6 / 6 / 8 / 8 + 1，Boss 6 / 6 / 8 / 8 + 招式 8。原作没有受击轨，`wound` 取 Die 开头约 0.1 秒的后仰姿势。
- **尺寸**照现有同档敌人（@2x 待机顶到脚：水月普通 36–50、高阶 60–64、精英约 72、中期 Boss 80–94、最终 Boss 126–168），按体型档放大，见下表。
- **规格**：`tools/spine_run_trial/cfg/sami_enemies_sprites.json`，每个运行时键给 `pixels`（= `enemy_pixels.json` 条目：anchor / frames / frame_size）和 `redraw`（= `enemy_redraw.json` 条目：frames / event_frames（按原作 OnAttack 事件）/ sample_times / loop / duration）。**游戏现在不读**；主题开关合入后并进 `game/themes/sami/data/` 再接刷怪。
- 对照图：`python tools/spine_px_enemy_cmp.py` → `build/spine_px/_sami_cmp/<id>_cmp.png`（原作参照 / 像素 @1x ×4 / 像素 @2x ×2，每动作一行取出手帧或中间帧）与 `sami_overview.png`。

### 5.2 清单

| 对象 | 本作 id | 档 | 帧框 @2x | 待机本体 @2x | 顶到脚 | 动作（帧数） |
|---|---|---|---|---|---|---|
| 染污躯壳 | `husk` | 普通 | 60 × 62 | 51 × 52 | 52 | idle 4、move 4、rush 4、attack 6、death 6、wound 1 |
| 坍缩构造体 | `drone` | 普通 | 64 × 34 | 59 × 25 | 25 | idle 1、move 1、attack 1、death 6、wound 1 |
| 歪曲施法者 | `caster` | 普通 | 62 × 68 | 37 × 58 | 58 | idle 4、move 4、rush 4、attack 6、death 6、wound 1 |
| 冰爆源石虫·α | `icebug` | 普通 | 90 × 52 | 58 × 38 | 38 | idle 4、move 4、attack 6、death 6、wound 1 |
| 雪怪小队破冰者 | `breaker` | 高阶 | 134 × 118 | 85 × 64 | 64 | idle 4、move 4、attack 8、death 6、wound 1 |
| 木裂战士 | `warrior` | 精英 | 104 × 90 | 79 × 71 | 71 | idle 6、move 6、attack 8、attack_b 8、death 8、wound 1 |
| 巨壳藤蔓 | `vinebox` | 稀有 | 94 × 74 | 67 × 46 | 52 | disguised 4、reveal 6、idle 1、move 6、attack 6、death 6、wound 1 |
| “邪魔的利刃” | `blade` | Boss | 142 × 106 | 81 × 89 | 90 | idle 6、move 6、attack 8、combat 8、death 8、wound 1 |
| “邪魔的利刃”，游荡者 | `wanderer` | Boss | 142 × 106 | 81 × 89 | 90 | idle 6、move 6、attack 8、combat 8、death 8、wound 1 |
| “萨米的意志” | `will` | Boss | 198 × 222 | 192 × 160 | 160 | idle 6、attack 8、surge_begin 8、surge_loop 6、surge_end 4、sigh 8、death 8、wound 1 |

动作说明：`rush` = 原作 Run 轨（躯壳受击暴冲、施法者停火突进用）；`attack_b` = 木裂战士 Attack_B（突进劈砍可用）；巨壳藤蔓 `disguised`（宝箱态 Idle）→ `reveal`（Start 起身）→ `idle` / `move`（逃跑）；利刃 / 游荡者 `combat` = 原作 Combat 轨（招式起手用）；意志 `attack` = 冰凌、`surge_begin / loop / end` = 自然涌动、`sigh` = 叹息（均为原作技能轨），意志不移动所以没有 `move`。

### 5.3 修图

1. **利刃的青色眼睛**：眼睛画在 Head 贴图里只占几个像素，量化时被并进灰白。利刃和游荡者是同一套骨骼和动画，游荡者的品红眼留得住，就按游荡者同帧眼睛像素的位置把利刃这几格换成原作青色（`#a9eddc` / `#62b7a6`，取自 Head 贴图）；两人的眼色都补进了调色板（`keep`）。
2. **坍缩构造体**：原作 Spine 本体只有墨色剪影 + 两端蓝灯，图鉴里的「黑核 + 白色光晕 + 横竖光芒」是游戏里另挂的特效。按图鉴头像在本体中心手补光核（`post_drone`）；原作 Die 轨是整体渐隐，二值透明后整段消失，死亡帧改成光核爆亮 → 本体按点溶解、光核收缩。悬浮起伏交给运行时 `hover`。
3. 其余几只没有手改；色调、眼色和衣服细节逐只对过原作（对照图第一列）。

### 5.4 已知问题 / 接入时注意

- 朝向：帧条保持原作朝向（朝右），运行时按 `e.fx < 0` 翻转，同水月。
- 破冰者 Attack 轨 3 秒、举刀很高，帧框 134 × 118 比本体大很多；接入时出手帧按 `event_frames`。
- 意志的帧框 198 × 222：招式轨里冰晶向上长，待机本体只有 192 × 160。
- 死亡帧除构造体外都是原作 Die 轨（倒地 / 跪下，没有渐隐），消失仍按水月的运行时淡出。
- 包体：80 张 PNG 共约 2.3 MiB（意志 8 条约 0.9 MiB）。

## 6. 全量名单（11-20 调研）

用户 11-20：范围扩到萨米全量（所有敌人和 Boss），今晚**只调研**——补收缺的 Spine、参照帧、头像，清单写全；像素化等选定处理方式（§7）后再批量做。名单按 docs/390 §3–§4（sami-research 分支），原作编号查 `enemy_handbook_table.json`。素材 11-20 起放 `F:\ArknightsSurvivors_build\kind-dijkstra\`（E 盘 `build/prts_ref`、`build/spine_px` 已整个挪过去，原位置留目录联接，工具路径不变）。

- 「进度」：**帧条** = §5 已出（处理方式待 §7 选定，选完按新方式重出）；**参照** = Spine + 参照帧 + 头像已收，未像素化；**缺** = 拿不到的项。
- 「目标 @2x」= 待机顶到脚的像素高（按 §5.1 同档口径）；宽度按 Spine 比例换算，巨型 Boss 宽 ≤ 320。
- 「工作量」：**小** = 套 `spine_px_enemy.py` 配置 + 对照检查，约 0.3 小时；**中** = 有特殊轨（起身、闪现、多段技能）或要手补一处，约 1 小时；**大** = 多段技能 + 胜利 / 决胜等专属轨、体型大，约 2 小时。同骨骼换贴图的变体按「小」。

| 对象 | 原作编号 | 样例 / 全量 | 档 | 原作动作轨（秒） | Spine 体型 | 目标 @2x（高 × 宽约） | 进度 | 工作量 |
|---|---|---|---|---|---|---|---|---|
| 染污躯壳 | `enemy_2043_smsbr` | 样例 | 普通 | Idle 1.0、Move 2.0、Run 0.67、Attack 1.17、Die 1.0 | 361 × 370 | 52 × 51 | 帧条 | 小 |
| 坍缩构造体 | `enemy_2045_smdrn` | 样例 | 普通 · 飞行 | 单帧姿势、Die 0.5 | 304 × 127 | 25 × 59 | 帧条（手补光核） | 中 |
| 歪曲施法者 | `enemy_2044_smwiz` | 样例 | 普通 · 远程 | Idle 2.0、Move 2.0、Run 0.67、Attack 1.67、Die 1.0 | 246 × 384 | 58 × 37 | 帧条 | 小 |
| 冰爆源石虫·α | `enemy_1067_snslime_2` | 样例（借用） | 普通 | Idle 1.0、Move 1.0、Attack 2.5、Die 1.0 | 350 × 231 | 38 × 58 | 帧条 | 小 |
| 雪怪小队破冰者 | `enemy_1069_icebrk_2` | 样例（借用） | 高阶 | Idle 2.0、Move 1.2、Attack 3.0、Die 1.0 | 466 × 349 | 64 × 85 | 帧条 | 小 |
| 木裂战士 | `enemy_2046_smwar` | 样例 | 精英 | Idle 1.67、Move 0.8、Attack_A / B 1.0、Die 0.67 | 497 × 446 | 71 × 79 | 帧条 | 小 |
| 巨壳藤蔓 | `enemy_2059_smbox` | 样例 | 稀有（宝箱） | Idle 2.0、Start 1.1、Move 1.33、Attack 1.0、Die 1.0 | 337 × 270 | 52 × 67 | 帧条 | 小 |
| “邪魔的利刃” | `enemy_2048_smgrd` | 样例 | 中期 Boss | Idle 2.0、Move 1.33、Attack 2.17、Combat 1.83、Die 1.0 | 425 × 463 | 90 × 81 | 帧条（借眼修色） | 中 |
| “邪魔的利刃”，游荡者 | `enemy_2049_smgrd2` | 样例 | 中期 Boss | 同利刃（同骨骼，另一套贴图） | 425 × 463 | 90 × 81 | 帧条 | 小 |
| “萨米的意志” | `enemy_2054_smdeer` | 样例 | 最终 Boss | Idle 4.0、Attack 3.0、Skill_01 Begin 3.0 / Loop 2.0 / End 0.67、Skill_02 2.67、Die 1.1 | 1425 × 1188 | 160 × 192 | 帧条 | 中 |
| 积雪银凇 | `enemy_2047_smtree` | 样例（装置） | 装置 | —（无 Spine，.skel 404） | — | 约 64 高（静态） | 缺 Spine；只有头像 | 中（按头像 + CG 手画静态 + 碎裂几帧） |
| 可汗片影 | `enemy_2060_smshdw` | 全量（EJ6） | 普通 | Idle 2.0、Move 1.1、Attack 2.0、Die 1.0 | 314 × 482 | 56 × 36 | 参照 | 小 |
| 王者友伴 | `enemy_2061_smhond` | 全量（EJ7） | 高阶 | Idle 1.33、Move 0.5、Attack 1.0、Die 1.0 | 687 × 388 | 64 × 113 | 参照 | 小 |
| 勘察用自走车 | `enemy_2062_smcar` | 全量 | 普通（我方科考车，撞敌） | Idle 3.2、Move 3.2、Die 1.0（无攻击轨） | 483 × 337 | 44 × 63 | 参照；**头像 404** | 小 |
| 乌萨斯裂兽 | `enemy_1108_uterer` | 全量（借用，利刃所指关） | 普通 | Idle 2.67、Move Begin 0.33 / Loop 0.6 / End 0.33、Attack 1.0、Die 1.0 | 349 × 277 | 44 × 55 | 参照 | 小 |
| 乌萨斯裂兽族母 | `enemy_1108_uterer_2` | 全量（借用） | 普通 | 同裂兽（同骨骼） | 349 × 278 | 44 × 55 | 参照 | 小 |
| 寒霜 | `enemy_1042_frostd` | 全量（借用，「寒霜无人机」） | 精英 · 飞行 | Idle 2.0、Move Begin 0.33 / Loop 2.0 / End 0.33、Die 1.0（无攻击轨，攻击用待机） | 472 × 252 | 40 × 75 | 参照 | 小 |
| 雪怪小队 | `enemy_1064_snsbr` | 全量（借用） | 普通 | Idle 1.0、Run_Loop 0.8、Attack 1.0、Die 1.0 | 440 × 365 | 50 × 60 | 参照 | 小 |
| 雪怪小队凿冰人 | `enemy_1069_icebrk` | 全量（借用） | 精英 | 同破冰者（同骨骼） | 466 × 349 | 64 × 85 | 参照 | 小 |
| 角兽 | `enemy_1303_mhshep` | 全量（借用，Ⅱ层 1-4） | 普通 | Idle 9.33、Move 1.27、Attack 0.8、Die 1.0 | 331 × 271 | 50 × 61 | 参照 | 小 |
| 雪怪术师组长 | `enemy_1068_snmage_2` | 全量（借用，4-8 / 6-2） | 普通 · 远程 | Idle 1.0、Move 1.33、Attack 1.17、Die 1.0 | 311 × 371 | 56 × 47 | 参照 | 小 |
| 坚岩冠兽 | `enemy_1307_mhrhcr_2` | 全量（借用，Ⅳ层 4-4） | 高阶 | Idle 1.67、Move 1.67、Attack 1.33、Die 1.0 | 392 × 361 | 64 × 70 | 参照 | 小 |
| 乌萨斯高级着铠术师 | `enemy_1110_uamord_2` | 全量（借用，意志关 b-4） | 精英 · 远程 | Idle 2.0、Move Begin 0.17 / Loop 1.0 / End 0.17、Attack 1.2、Die 0.83 | 225 × 347 | 70 × 45 | 参照 | 小 |
| 陷落雪祀 | `enemy_2050_smsha` | 全量 | 中期 Boss | Idle 2.0、Move 0.8、Attack 1.5、Skill 1.67、Die 1.8 | 484 × 476 | 90 × 92 | 参照 | 中 |
| 空洞雪祀 | `enemy_2051_smsha2` | 全量 | 中期 Boss（变体） | 同陷落雪祀（同骨骼） | 484 × 477 | 90 × 92 | 参照 | 小 |
| 纠缠藤蔓 | `enemy_2052_smgia` | 全量 | 中期 Boss | Idle 2.67、Move 2.67、Attack 1.83、Skill 1.83、Die 2.0 | 525 × 564 | 94 × 88 | 参照 | 中 |
| 古老藤蔓 | `enemy_2053_smgia2` | 全量 | 中期 Boss（变体） | 同纠缠藤蔓（同骨骼） | 525 × 564 | 94 × 88 | 参照 | 小 |
| 「木裂」埃克提尔尼尔 | `enemy_2055_smlead` | 全量 | 最终 Boss | Idle 3.33、Move_A 1.33、Move_B 0.87（自我泯灭疾奔）、Attack 2.5、Die 1.0 | 359 × 557 | 150 × 97 | 参照 | 中 |
| 无垠回荡克雷松 | `enemy_2056_smedzi` | 全量 | 最终 Boss | Idle 4.0、Attack 3.17、Move Begin / End 0.67（Loop 0 秒 = 闪现中不可见）、Die 6.0（另有 Die Begin / Loop / End） | 605 × 613 | 150 × 148 | 参照 | 中–大（闪现进出要配特效） |
| 哈兰杜汗，大地之鞭 | `enemy_2057_smkght` | 全量 | 最终 Boss（双王） | Idle 1.67、Move 1.87、Attack 2.03、Skill Begin 1.43 / Loop 1.0 / End 2.1（征服）、Victory 1.77、Die 2.5 | 810 × 553 | 140 × 205（12-28 收小：117 × 171） | 参照 | 大 |
| 路加萨尔古斯，历法之王 | `enemy_2058_smlion` | 全量 | 最终 Boss（双王） | Idle 1.5、Move 1.5、Attack 1.67、Combat 1.67、Skill_1 Begin / End（瞬身）、Skill_2 Begin / Loop / End（敕令）、Victory 1.0、Die 3.0 | 826 × 539 | 140 × 215（12-28 收小：117 × 180） | 参照 | 大 |

合计 31 个对象：样例 11（帧条 10 + 积雪银凇缺 Spine），全量 20（参照已收齐，头像只缺自走车 1 张，torappu 404）。估计工作量：其余 20 只约 11 小时（小 14 × 0.3 + 中 3 × 1 + 中–大 1 × 1.5 + 大 2 × 2），加上 §5 已出的 10 只按选定方式重出约 1 小时，积雪银凇手画约 1 小时。

**运行时键名**（萨米数据会话 11-20 定，`claude/sami-enemy-data` 的 docs/392 §10.0、§11.1，`enemies.json` 的 `tex_final` 已按此写）：`e_sami_<本作 id>`，后缀照 §5.2。样例 10 只 = husk / drone / caster / icebug / breaker / warrior / vinebox / blade / wanderer / will；全量新增 = snsbr（雪怪小队）/ uterer / uterer2 / mhshep / snmage / rockback（坚岩冠兽）/ hound / shadow / frostd / uamord。数据会话名单里**没有**的：凿冰人（同族已有破冰者，不收）、自走车、其余中期 / 结局 Boss（数据会话还没排到）；这些出帧条前先跟数据会话对 id。`tools/prts_spine.py` 的素材键（`sami_shell`、`snow_sbr` 等）只是下载用，不是运行时名。

没收的：
- docs/390 §4 各层「主要借用」里的通用敌人（囚犯、源石虫、萨卡兹、呼啸骑士团学徒、士兵、狙击步兵、乌萨斯突击者、军用猎狗、萨卡兹魔剑士、提亚卡乌各兵种、倾轧者、末路狂徒、特工组长、残党、高塔术师、量产巨像）：跟冰原无关，数据会话的 docs/392 §11.1 也不收。
- 随机打劫者（鸭爵 / 高普尼克 / 流泪小子）：水月已有鸭爵，萨米沿用。
- 国度（地块效果，无模型）、萨米的意志另一个编号 `enemy_9033_acdeer`（别的活动用的版本）。

工具改动：`tools/prts_spine.py` 的 `ENEMY` 表补了这 20 个键（`sami_shaman` 等）；`tools/prts_spine_render.js` 跳过包围盒算出 NaN 的姿势（克雷松闪现中的 Move_Loop 姿势会让整张参照帧空白）。

## 7. 处理方式候选（11-20）

用户 11-20：先挑 2 只样例出几种处理方式，选定后再批量做其余敌人。挑的是染污躯壳（普通、人形、小）和萨米的意志（最终 Boss、大、雪白高光多），两头各一只。

| 候选 | 做法 | 看点 |
|---|---|---|
| A 现行 | 64 色（意志 96 色）+ 外描边（`#0a1418`，混 55%）——即 §5 已出的帧条 | 跟干员 B 方案一致；暗面偏深 |
| B 无描边提亮 | 去外描边、只留原作线稿；明度按 v^0.8 提亮暗部 | 更接近原作亮度，在深色地面上轮廓较弱 |
| C 少色平涂 | 24 色（暗面并块）+ 纯色硬外描边 | 更像手绘像素、轮廓最清楚；细节（意志的冰晶纹、躯壳的皮毛）丢得最多 |

- 出法：`python tools/spine_px_enemy.py husk will --variant <A|B|C> --out <目录>`（候选写到候选目录，不进 `game/`）；对照：`python tools/spine_px_enemy_cmp.py --variants <目录>` → 每只一张 `<id>_variants.png`（行 = 候选 × 动作，列 = 原作 / @1x ×4 / @2x ×2）+ `sami_variants_overview.png`。
- 候选图在 `F:\ArknightsSurvivors_build\kind-dijkstra\sami_candidates\`。
- 用户选定后：把选中的参数写进 `ENEMIES` 缺省值，重出 §5 的 10 只，再按 §6 顺序做全量（普通 / 精英 → 其余 Boss）。
- 11-20 加候选 D（用户嫌 A 太黑太淡、B / C 发灰）：原图提亮 v^0.8 + 饱和 ×1.25 再量化，最亮 3% 单列 12 色，主色按色相拉开明度 ×1.18，描边 = 本色压暗 45%（`spine_px.py` 的 `palette_prebuilt`）。另出深色地面 A / D 对照 `sami_ground_A_vs_D.png`。
- **11-20 用户定 A**（现行参数不变，§5 的 10 只不用重出）。

## 8. 全量帧条（11-20，处理方式 A）

用户 11-20：用 A 把其余 20 只批量出完，**只放 F 盘、不进 `game/`、不接入**。

- 出法：`python tools/spine_px_enemy.py <id…> --dst F:/ArknightsSurvivors_build/kind-dijkstra/sami_px`（1 倍对照写 `<dst>/1x`）；规格照写 `tools/spine_run_trial/cfg/sami_enemies_sprites.json`。对照：`python tools/spine_px_enemy_cmp.py --dst <同上> <id…>` → `build/spine_px/_sami_cmp/<id>_cmp.png`，总览 `sami_full1–4_overview.png`。
- id（萨米数据会话 11-20 确认）：已有 10 只 = shadow / hound / uterer / uterer2 / frostd / snsbr / mhshep / snmage / rockback / uamord；新定 10 只 = icechisel / car / shaman / shaman2 / vine / vine2 / lead / cresson / khan / lion。数据会话说明：凿冰人用户 11-19 定为不用（只用破冰者），自走车算友方物件；六个中期 / 结局 Boss 的数据位由 docs/393 Boss 会话按这些名字建。
- 结果（@2x 框 / 待机顶到脚）：全部落在 §6「目标 @2x」±2 像素内。最大的是路加萨尔古斯 336×286（画布放到 576，瞬身落地 `blink_in` 才不贴边）、哈兰杜汗 320×316。
- 待机宽：哈兰杜汗 204、路加萨尔古斯 214，都 ≤ 320。
- 12-28 两位收小（×0.84，用户嫌人形 Boss 太大）：框路加 282×242、哈兰 268×266，待机顶到脚都是 117，宽 180、171。见 [448](448_sami_boss_gap_1222.md) §10.14。
- 动作取法：Move_Begin / Loop / End 三段的只取 Loop 作 move；雪怪小队取 Run_Loop。寒霜、自走车原作没有攻击轨，没出 attack。
- 招式动作：
  - 木裂：rush = Move_B（自我泯灭疾奔）。
  - 克雷松：blink_out / blink_in = Move_Begin / End，Loop 0 秒闪现中不出；death 取整段 Die 6 秒 10 帧。
  - 哈兰杜汗：conquer_begin / loop / end = Skill 三段。
  - 路加萨尔古斯：combat、blink_out / in = Skill_1，edict_begin / loop / end = Skill_2。
  - 双王的 Victory 轨没出。
  - 12-23 补：双王每一招的动作（举刀发令、征服三段、收剑握拳、敕令三段、瞬身出入，共 11 条）由 `tools/spine_px_pose.py` 从同一套骨骼取样拼出来，帧条和用法见 [448](448_sami_boss_gap_1222.md) §9.3。
- 已知：
  - 寒霜的 Die 是整体渐隐，二值透明后几乎不变（同坍缩构造体），接入时要补溶解或特效。
  - 路加萨尔古斯 blink_in 前几帧不可见，是原作如此。

## 9. 像素尺度统一到水月（11-20）

用户发现萨米的像素颗粒比水月敌人细。协调人量过：水月敌人的 @2x 全是 1 倍最近邻 ×2（2×2 块一致率 1.00），萨米之前的 @2x 是原生直出（约 0.84）。

- 改法：`spine_px_enemy.py` 缺省改成 @2x = 1 倍帧条最近邻 ×2，旧口径留 `--native2x`。1 倍本来就是原生出图（Spine 按 0.5 倍逐附件像素化，再加 1 倍下的 1 像素描边），不是从 @2x 缩的，所以没有重出，只用 `--no-render` 重新裁框。调色板仍是 A，尺寸与 anchor 不变。
- 范围：30 只全部重出到 `F:\ArknightsSurvivors_build\kind-dijkstra\sami_px`（样例 10 只的 F 盘版也已换新）。积雪银凇没有 Spine，不在其中。`game/art/enemies/sami/` 里 11-20 早先提交的样例 10 只仍是原生 @2x，接入时要换成 F 盘版。
- 对照：`python tools/spine_px_enemy_cmp.py --dst <F 盘目录> --scale` → `sami_scale_vs_deepsea.png`（@2x 原大，雪地色底）与 `_x2.png`。每只萨米配一只待机高度最接近的水月敌人。萨米 30 只、水月 27 只的 2×2 块一致率都是 1.00。

## 10. 接进萨米主题（11-25，分支 claude/sami-enemy-sprites，从 e0c7abe36 拉）

用户 11-25：「先去做一下画面」。萨米 Boss 脚本和普通怪特质在 claude/sami-enemy-data（e0c7abe36），画面原来全是水月占位（enemies.json 的 tex）。

- 帧条：直接用 §9 的 F 盘版（`F:\ArknightsSurvivors_build\kind-dijkstra\sami_px`，@2x = 1 倍 ×2，处理方式 A），没有重渲。
- 装法：`python tools/install_sami_enemies.py --src <F 盘目录> --imports`，可重复运行。
  - 按 `themes/sami/data/enemies.json` 的 tex_final，装现有敌人帧条契约里的本体（待机）/ `_move` / `_attack` / `_death` / `_wound`。这几条是 world.gd / game.gd 读的。Boss 另装 1 倍（boss_intro 读）。
  - 28 只全装：样例 10 + 全量 18。凿冰人、自走车不在敌人表里，没装。原作专属轨（rush、combat、surge、sigh、skill、blink、conquer、edict 等）代码不读，不进包。
  - 装好后 `art/enemies/sami/` 共 190 张，旧的原生 @2x 样例和契约外动作已删。新 png 的 .import 由 Godot 在 F 盘临时工程生成，fix_alpha_border 改为 false，同现有敌人。
  - `enemies.json` 的 tex 改成 tex_final。
  - `themes/sami/data/enemy_pixels.json` / `enemy_redraw.json` = 水月同名文件 + 萨米条目，萨米局里鸭爵等仍读水月贴图。`theme.json` 指过去；水月主题文件一个字不动。
  - `art.gd` V6_FRAMES 新加一段「sami 死亡帧条」（28 条，[帧数, 帧数 / 原作时长]）。
- 尺寸：沿用 §2 的体型档（@2x 顶到脚）：
  - 普通 25–58；高阶、精英 63–71。
  - 中期 Boss 90–93；结局 Boss 139–160（意志宽 192）。
  - 美术像素与水月同为 2 屏幕像素，Boss 明显大于普通怪。
  - 脚底锚点 = 规格 anchor（原作原点，脚底）；色调、瞳色沿用处理方式 A（11-20 用户定）。
- 局内对照：`python tools/sami_enemy_shots.py --out F:/ArknightsSurvivors_build/sami_enemy_sprites`。
  - 每只一局 `--theme=sami --spawntest=<id> --spawnhold`，取第 48 帧 1280×720 整屏截图，按 `SPAWNPOS` 行给的屏幕位置裁一块，左原作右局内，拼成 `sami_enemy_ingame_vs_canon.png`（另有 `_x2`）。
  - `--spawnhold` 是 autotest.gd 新加的开发参数，只截图用：敌人刷远一点、不动（spd 0）、打不死（hp 1e9）、萨米 Boss 不选招（busy_t），每张截图打印 SPAWNPOS。
  - 截图口径：
    - 敌人朝向队长（左），白色细边是光学观感的朝灯亮线。
    - 木裂刷出就带自己的粉色圈。
    - 意志刷出点正好压在地图大石上，下半身被石头挡住。这两处是截图位置问题，不是帧条问题。
- 验证：
  - `theme_parity --ref e0c7abe36` 7 局一致（水月零差异）。
  - 快检相关项：asset_lint / asset_index / data_lint / px_lint 通过。
  - art_lint 的 FAIL 全是干员（夕、菲亚梅塔等），与本分支无关。
- 已知：
  - 寒霜、坍缩构造体的死亡是原作整体渐隐，二值透明后几乎不变；坍缩构造体已手补光核溶解，寒霜还没有。
  - 克雷松死亡 10 帧 6 秒，偏长。
  - 原作专属招式轨还没接（等 Boss 会话要用时再装）。

## 11. 像素密度体检（11-25，用户「萨米 Boss 像素和背景像素不匹配」）

量法：`tools/px_density_probe.py`（每只一局 `--spawntest --spawnhold --bal=render/optical_int_zoom=1`，1280×720 下 1 美术像素恰好 = 2 屏幕像素），
按地面像素格的相位量每块区域的跳变落格率 / 1 像素色块 / 2×2 同色块。数据 `F:/ArknightsSurvivors_build/px_density/px_density.json`，
放大对照 `px_grid_cmp.png`（40×40 格 ×6 + 白色格线）。

| 对象 | 1 美术像素 = 几格 | 跳变落在地面格线 |
|---|---|---|
| 萨米 / 水月 地面 | 1 | 100% |
| 队长（水月） | 1 | 99.7% |
| 萨米 普通（躯壳、友伴）/ 精英（寒霜、着铠术师） | 1 | 98.7–99.8% |
| 萨米 结局 Boss（意志、木裂、克雷松、哈兰杜汗） | 1 | 99.7–100% |
| 水月 普通 / 精英 / 结局 Boss（伊莎玛拉、伊祖米克） | 1 | 99.5–99.9% |
| **萨米 中期 Boss（利刃、雪祀）、水月 中期 Boss（卡门）** | **1.35（1 或 2 格交替）** | 98.8–99.8% |

结论：
1. 光学档把整个世界层（地面 / 敌人 / Boss / 干员）画进同一张低分辨率缓冲，网格全场一致，不存在「混了别的网格」。
2. 不匹配来自 `balance.json render/mid_boss_scale = 1.35`（docs/283 A1「中期 Boss 不明显」）：中期 Boss 在缓冲里按 1.35 倍重采样，
   一个美术像素有时占 1 格有时占 2 格，块大小不匀、比周围粗。萨米主题实际用的是 `waves_full.json` 的中期池
   （利刃 / 雪祀 / 藤蔓 / 游荡者 / 空洞雪祀 / 古老藤蔓），6 只全中。水月中期 Boss（塑路者 1.2、伊比利亚 / 卡门 / 主教 / 执政官 / 不朽者 1.35）同样不匀，只是手绘平涂色块大、不显。
3. 结局 Boss、普通、精英都是 1:1，Spine 像素化本身的格子与水月一致（§9）。
4. 观感差的另一半：萨米 Spine 帧条 55–95 色，水月手绘 12–25 色、地面色块平均 4.6 格宽；萨米色多、过渡细，近看像「更高清」。不是网格问题。
5. 另：桌面缺省镜头不是整数倍（1080p 下 1 美术像素 = 2.52 屏幕像素，720p 1.68），整张缓冲统一非整数放大，所有对象一样，不是萨米独有；`render/optical_int_zoom` 是现成旋钮（docs/139），会改可见范围。

统一方案（全场 1 美术像素 = 1 格，Boss 靠多画像素变大）：
- A 萨米 6 只中期 Boss 重出：`spine_px_enemy.py` 的 scale ×1.35、canvas ×1.35 重渲本体 / move / attack / death / wound + 1 倍，`install_sami_enemies.py` 重装；
  `balance.json` 加 `render/mid_boss_scale_<blade|wanderer|shaman|vine|shaman2|vine2> = 1.0`（只按萨米类型名覆盖，水月不变）。机器时间约 30 分钟 + 一轮对照表。
- B 水月 6 只中期 Boss：手绘帧条要按 1.35 倍重画（Codex 单，量大），或保持现状（平涂不显）；建议另行决定。
- C（可选）萨米帧条降色到约 24 色（`colors` 参数）贴近水月平涂感，先出 2–3 只样张再定。
- D（可选，全局）桌面整数镜头：开 `optical_int_zoom` 会改视野，需用户看实机。

### 11.1 方案 A 已做（11-25，协调人按用户意见派）
- `tools/spine_px_enemy.py`：利刃 / 游荡者 / 陷落雪祀 / 空洞雪祀 / 纠缠藤蔓 / 古老藤蔓 scale ×1.35（0.194→0.2619、0.189→0.2552、0.167→0.2254），canvas 256→352、320→448；
  全部帧条（本体 / move / attack / death / wound + Boss 1 倍）重渲重装，1 倍本体高 53→71、59→78、51→68。
- `balance.json render/mid_boss_scale_<上述 6 个 id> = 1.0`：画面不再放大像素格；水月中期 Boss 仍 1.35（用户定不修）。
- 对照：`F:/ArknightsSurvivors_build/px_density/mid_boss_before_after.png`（改前 / 改后整体同大小，放大块：改前 1 或 2 格、改后 1 美术像素 = 1 格）；探针落格率 99.7–99.9%。
- 坑：改了已有 png 的内容后 `godot_runner.ensure_imported` 只补缺失导入、不认源文件变了，测试仍读旧贴图（第一次对照图改后反而变小）；改图后先 `Godot --headless --path game --import` 一次。
- theme_parity 7 局一致；data_lint / asset_lint / px_lint 通过。

### 11.2 萨米 Boss 特效像素格体检（11-25，协调人追加；只量不改）
- 对象：`claude/sami-enemy-fx` dbb33e88d 的 `tests/sami_fx_demo.tscn`（利刃组 + `--final` 结局四 Boss 组），`--z1 --nokingdomdraw --bal=render/optical_int_zoom=1`，
  `--write-movie` PNG 序列 30 帧（临时只读工作树 F 盘，量完已删；样帧与脚本留 `F:/ArknightsSurvivors_build/px_density/fx/keep`、`fxmeasure.py`）。
- 结果（落格 = 跳变落在地面像素格线上的比例，严格同色；同帧地面基线 97–98.5%）：
  预警虚线圈 99.0% · 碎冰 98.2% · 黑烟 99.3% · 刃雨 98.1% · 弹 + 拖尾 97.8% · 圈预警 + 光晕 96.8%（框里带了高清干员层）· 光柱 99.2% · 程序粒子（日晷）88.7%（同帧地面也是 89.4%）。
  每块的 2×2 格内色差 99 分位都是 1（格内没有渐变）→ 特效、程序粒子（fx_grains 同世界可见层）、光学拖尾 / 光晕 / 光池全部按 1 美术像素 = 1 格量化，
  没有高分辨率细线、没有抗锯齿糊边、没有非整数缩放。
- 唯一偏低的日晷帧是**全屏一致**的：镜头跟随移动时低分辨率世界层按亚像素补偿平移（optical.gd ①「滚动不顿挫」），最近邻放大后整屏出现 1 / 3 像素宽的格，地面同样受影响；
  不是特效问题，也不是萨米独有。桌面非整数镜头同理（用户定暂不改）。
- 对照图：`F:/ArknightsSurvivors_build/px_density/fx/fx_grid_cmp.png`（每块 36×36 格 ×5，灰线 = 地面像素格）。
