# 39 · 代码结构与界面分层

> 12-29 按当时的代码整篇重写（docs/465 第一步；底子 `claude/sami-endings` 的 `b48c61602`）。旧版停在 10 月，在 git 历史里。12-30、12-31 第二步删完旧代码后，行数和几个名字改过一次。
> 只想知道「现在必须守什么」，读规格卡 [spec/code.md](spec/code.md)。哪里乱、按什么顺序整理，读 [docs/465](465_code_structure_review.md)。
> 别处按节号引用本文（§3 界面、§4 干员接口、§7 敌人字段、§8 画法缓存），改的时候节号别动。

## 1. 目录一览

游戏代码 24.2 万行，都在 `game/` 下面：公共的在 `game/scripts/`，只属于一个主题的在 `game/themes/<id>/`。每个脚本开头几行写着它管什么，下面只列到目录和主要文件。

### 1.1 分层

箭头是「可以引用」，只能往下。现状还没全做到，差在哪里见 docs/465 §2.1；新代码照这个来，有自动检查（`tools/arch_lint.py`）看着不再变多。

```
主题 themes/<id>/       一个主题的数据、机制、Boss 画面、界面、贴图
        │  只经 theme.json 和机制接口接进来；公共代码不写主题名、不写怪物编号
        ▼
game.gd                 对局状态、每帧次序、把各模块建起来
        │
        ├─ screens/     界面：读状态来画，操作交给 run/，自己不结算
        ├─ render/      世界画面：读状态来画，不改规则要用的字段
        ├─ run/         规则：刷怪、伤害、掉落、升级、终结技、连携
        ├─ characters/  干员：碰敌人只走 op_api
        └─ enemies/     敌人行为、敌弹池、预警、Boss 招式
                │
                ▼
             core/      数值表、存档、属性、主题清单。不认识 game.gd
```

### 1.2 目录

| 目录 | 行数 | 装什么 | 主要文件 |
|---|---|---|---|
| `scripts/`（根） | 2.4 万 | 对局总管、标题、图鉴、设置、音效、触屏手柄 | `game.gd` 对局状态和每帧次序；`title.gd` 标题；`gallery.gd` 图鉴；`settings.gd`（全局 `Cfg`）设置和存档；`sfx.gd`（全局 `Sfx`）音乐音效；`art.gd` 贴图加载；`ui.gd` 控件和配色；`relic_fx.gd` 藏品效果；`endings.gd` 结局和节点卡；`boss_ai.gd` Boss 分派 |
| `scripts/core/` | 0.9 万 | 不依赖对局的底层 | `balance.gd` 数值旋钮；`stat_block.gd` 属性计算；`theme_pack.gd` 主题清单；`theme_mechanic.gd` 机制接口；`theme_save.gd` 存档分主题；`contract.gd` 危机合约；`meta.gd` 认知塑造；`roster.gd` 寻访；`crash_box.gd` 崩溃前快照；`bot.gd` 平衡机器人 |
| `scripts/run/` | 2.6 万 | 对局规则 | `spawner.gd` 刷怪；`enemies.gd` 敌人每帧；`combat.gd` 伤害结算；`weapons.gd`、`pickups.gd`、`progression.gd`、`shop.gd`；`afflict.gd` 负面状态；`time_dilation.gd` 时间缩放；`telemetry.gd` 数据记录；`autotest.gd` 自动测试（不进正式包） |
| `scripts/run/ult*.gd`、`ult_op/` | 含上面，`ult_op/` 另 0.4 万 | 终结技：框架在 `ult.gd`，瞄准 `ult_aim.gd`，每人一份在 `ult_op/<id>.gd` | 连携在 `skill_link.gd`、`link_v2.gd`、`link_bond.gd` |
| `scripts/enemies/` | 0.3 万 | 敌人通用行为 | `enemy_ai.gd` 小怪行为；`shot_pool.gd` 敌弹、抛物、冲击环的推进；`telegraph.gd` 预警的登记、判定、结算；`boss_patterns.gd` 数据招式轮换 |
| `scripts/enemies/bosses/` | 水月 0.8 万，`sami/` 1 万 | 每只 Boss 的招式和判定，一只一个文件，共用 `boss_base.gd`；萨米的再共用 `sami/sami_boss.gd` | 最终 Boss 的连段另放（`ishar_combos.gd`、`paranoia_combos.gd`） |
| `scripts/characters/` | 1.0 万 | 编队和干员 | `squad.gd` 编队；`character.gd` 干员基类；`data_operator.gd` 按数据跑的干员；`op_api.gd` 干员碰外面的唯一接口；`doctor.gd` 博士 |
| `scripts/characters/blocks/` | 2.6 万 | 干员技能积木 | `ob_*.gd` 是大家共用的，`seg_<id>.gd` 是某个干员专属的 |
| `scripts/render/` | 4.6 万 | 世界画面 | `world.gd` 图层调度和敌人本体；`world_*_draw.gd` 从它拆出去的各层；`vfx.gd` 特效；`fx_pxplane.gd` 加 `fx_pxplane_<缩写>.gd` 是各干员的专属特效；`boss_bullet_draw.gd` 敌弹；`boss_pose.gd` Boss 姿势；`px_cells.gd`、`px_seq.gd`、`tri_batch.gd` 成批画 |
| `scripts/screens/` | 3.9 万 | 全部界面 | `hud.gd` 局内 HUD 分派；`hud_v3.gd` 指挥台；`choice_panel.gd` 选卡和弹窗框架；`settlement_screen.gd` 结算；`headhunt.gd` 寻访；`contract_screen.gd` 危机合约；`title_*.gd` 标题各页 |
| `scripts/world/map.gd` | 0.2 万 | 地图：铺地、景物、碰撞、氛围 | 地图数据在 `themes/<id>/data/maps/` |
| `themes/deep_sea/` | 1.1 万 | 水月主题 | `mech/mech_*.gd` 机制；`mech/*_canon.gd` 每只 Boss 照原作的画面；`mod/` 骑士、鸭爵、伊莎玛拉遭遇 |
| `themes/sami/` | 2.6 万 | 萨米主题 | `mech/mech_fx.gd` 敌人特效总文件；`mech/*_canon.gd`、`twin_*.gd` 各 Boss 画面；`ui/` 主题界面 |
| `game/data/` | — | 两个主题共用的数据 | `balance.json` 数值；`characters/<id>.json` 干员；`cards.json`、`meta_tree.json` |
| `themes/<id>/data/` | — | 主题自己的数据 | `enemies.json` 敌人；`waves.json` 刷怪；`relics.json`、`relic_effects.json` 藏品；`events_v2.json` 事件；`strings.json` 换掉的文案 |
| `game/tests/`、`tools/` | — | 测试和工具，都不进游戏包 | 不用的归在 `tools/archive/` |

### 1.3 对局里从哪儿找到一个模块

对局代码里 `g` 就是 `game.gd`。模块都挂在它身上，写 `g.<字段>.<函数>`：

| 字段 | 文件 | 管什么 |
|---|---|---|
| `spawner` | `run/spawner.gd` | 刷怪、造敌人（`new_enemy`、`spawn_enemy`） |
| `enemies_sys` | `run/enemies.gd` | 敌人每帧更新、找最近的敌人 |
| `eai`、`bai` | `enemies/enemy_ai.gd`、`boss_ai.gd` | 小怪行为；Boss 分派 |
| `shots`、`tele` | `enemies/shot_pool.gd`、`enemies/telegraph.gd` | 敌弹推进；预警 |
| `combat`、`afflict` | `run/combat.gd`、`run/afflict.gd` | 伤害和受击；神经损伤、侵蚀 |
| `squad` | `characters/squad.gd` | 编队里的干员 |
| `ult` | `run/ult.gd` | 终结技，连携也从这里进。`ult/on` 关掉时是空 |
| `weapons_sys`、`pickups`、`progression`、`shop_sys` | `run/` 同名文件 | 我方子弹、掉落、升级和藏品发放、商店规则 |
| `rfx`、`endg` | `relic_fx.gd`、`endings.gd` | 藏品效果；结局和节点卡 |
| `mechs`、`mech_by_id` | 主题清单里写的 | 主题机制，见 §1.5 |
| `foe`、`beacon_sys` | 同上，常用的两个单独留了名字 | 萨米的敌人行为；水月的灯标。别的主题是空，用前先判空 |
| `ishar`、`duck`、`knight` | 主题清单 `modules` 段 | 主题专属模块，没有的主题是空（骑士换成空壳 `core/knight_none.gd`） |
| `world`、`vfx`、`map`、`optical` | `render/`、`world/map.gd` | 世界画面、特效、地图、光照 |
| `hud_view`、`panel_ui`、`shop_ui`、`settlement`、`stats_screen` …… | `screens/` | 各个界面 |
| `music_dir`、`telemetry`、`perf_rep` | `run/`、`core/` | 配乐、数据记录、性能报告 |
| `tdil`、`cam_fx` | `run/time_dilation.gd`、`run/cam_fx.gd` | 慢动作、镜头推拉。各只有这一个入口 |

全局能直接写名字的有五个（`project.godot` 的 autoload）：`Cfg` 设置、`Sfx` 声音、`Pad` 手柄、`Cloud` 云存档、`MedalToast` 蚀刻章提示。

### 1.4 每帧次序

全写在 `game.gd` 两个函数里，从上到下固定。改动次序就会改变同种子结果。

**`_process`（每个画面帧一次）**：界面动效时钟和引导 → 状态变化（进入胜负时局外结算）→ 时间缩放 → 内存和帧率护栏、分帧预读 → 对局推进 `_update` → 画面状态 `world.update_visuals` → 配乐 → Boss 登场、选卡动画 → 让各画布重画。
对局推进时，`play_clock.gd` 把这一帧的时间拆成不超过 1/60 秒的小步，每步调一次 `_update`。

**`_update`（每小步一次）**：

1. 走时间，属性同步 `sync_stats`，队长移动和冲刺，回复。
2. `arena.step`，再逐个调机制的 `on_player_tick`，然后是护盾。
3. `spawner.update` 刷怪，合约敌招，鸭爵。
4. `enemies_sys.build_grid`、`enemies_sys.update`：敌人分三段，先决定、再移动、最后结算。
5. `squad.update` 干员，`weapons_sys` 无人机和我方子弹，骑士，触屏。
6. `shots.step` 抛物、敌弹、冲击环，`tele.update_warns` 预警到点结算。
7. `enemies_sys.update_status` 负面状态，`rfx.tick` 藏品。
8. `endg.update` 结局，逐个调机制的 `on_world_tick`，商店，掉落。
9. `vfx.update`，清掉死掉的东西，判倒下和胜利，最后看要不要弹选卡。

画的次序在 `render/world.gd draw_world`：地面和机制地面件 → 预警和光环 → 掉落 → 影子 → 单位按前后排 → 机制空中层 → 护盾、无人机 → 我方子弹 → 特效 → 敌方顶层和敌弹。HUD 是另一张画布。

随机数分开用：规则只用 `g.rng` 和它分出来的 `rng_spawn`、`rng_enemy`、`rng_drop`、`rng_op`，画面只用 `g.vrng`。

### 1.5 主题包

`themes/<id>/theme.json` 是清单：用哪些数据文件、哪些机制、哪些专属模块、哪些界面。`core/theme_pack.gd` 按它读，公共代码要主题数据一律经它拿路径。

- **机制**（`mechanics` 段）：继承 `core/theme_mechanic.gd`，只写用得到的挂钩，例如 `on_player_tick`、`on_world_tick`、`draw_ground`、`draw_front`。挂钩全表在那个文件开头。**清单里的先后就是每帧调用的先后，挪一行会改变同种子结果。**
- **模块**（`modules` 段）：公共代码要直接点名用的东西，例如骑士。
- **存档**：`core/theme_save.gd` 把进度按主题分开存。
- 一个主题的目录里不许指着另一个主题的目录。单独出一个主题的包时，别的主题会被整个删掉。

### 1.6 画面开关

- 数值和开关都在 `game/data/balance.json`，代码里写 `Bal.v("段/名字", 缺省值)`。临时改用 `--bal=段/名字=值`，多个用空格隔开。
- 新做法等用户看的时候可以放一个开关，定了就把旧的一侧和开关一起删，规矩见 spec/code.md §3。要和旧代码比画面，改之前用 `tools/probes/game_snap.py` 存一份 `game/`，再用 `tools/probes/px_ab.py --oldgame=<那一份>` 比，不在代码里留旧写法。

## 2. 模块写法

- 每个模块 `extends RefCounted`，在 `_init(game)` 里收下 `g`。模块这边的 `g` 带类型（`const Game = preload("res://scripts/game.gd")`、`var g: Game`），写错 `game.gd` 的变量名，加载时就报。
- 这种模块，`game.gd` 那边必须用 `load`、**不带类型**：`var spawner = load("res://scripts/run/spawner.gd").new(self)`。两边都 `preload` 对方，三十多个脚本会在读 `game.gd` 时一次全编译，手机网页内存会涨到撑不住（docs/50 §51）。代价是模块之间互相调用没有编译检查，靠 `tools/arch_lint.py` 的「接线」这一项补。
- 不引用 `game.gd` 的脚本，`game.gd` 才可以 `preload` 它，现有的 `BuildGuide`、`BossBench`、`RunSetup` 都是这样。给它们加上 `preload` 回来的引用，就又成了一圈。
- 局里不一定用到的界面和演出，写成用到才读的取值函数，照 `boss_intro`、`result_screen` 的样子。
- 开局先读哪些脚本，记在 `data/boot_game_order.json`。加删模块、改了开头的引用以后，跑一遍 `python tools/gen_boot_order.py`。
- 只有自己用的状态放在模块里。多个模块都要读的才放 `game.gd`，那边的变量个数只准减不准增。
- 名字带下划线开头的是自己用的，外面不要直接调。外面需要，就去掉下划线当公开函数。
- **一个文件太大、要拆出一块**：拆出去的那块如果要存着原来的对象，用弱引用 `weakref(…)`，照 `render/fx_edge.gd` 的写法。两边都直接存着对方，打完一局谁也收不掉，会一直留在内存里。
- 被 `set("名字", …)`、`get("名字")` 按字符串访问的变量（例如 `STAT_SYNC` 表里的）必须留在 `game.gd`。
- 「先问有没有这个函数，没有就算了」的写法（`has_method`、`"名字" in 对象`）少用。名字写错了不会报错，只会静静走另一边。确实要用，那个名字必须在别处真的有。

## 3. 界面层约定（screens/）

目的：以后换风格、调布局、加面板，只动 `screens/` 和 `ui.gd`，不碰玩法。

1. **一个界面一个文件**，管自己的布局和绘制。配色、字体、控件只用 `ui.gd`（docs/37），不在界面里写颜色常量。
2. **只读状态**：从 `g` 读对局状态来画，不在绘制里改状态。计时、动画插值这类只管画面的除外。
3. **操作交给规则层**：按钮、选卡、购买都调 `run/` 的函数，例如 `g.progression.pick(i)`、`g.shop_sys.buy(i)`，界面自己不结算。
4. **由 HUD 分派**：`screens/hud.gd` 按 `g.state` 把全屏界面交给对应模块画。加一个全屏界面，是一个新文件、在这里加一个分支、`game.gd` 加一个字段和一个状态。按键、配乐、自动测试的机器人里还有几处按状态分的判断，要一起补。
5. **弹窗框架共用**：面板、标题、按钮、提示都在 `screens/choice_panel.gd`（`g.panel_ui.button(...)` 等），商店也用它。
6. **局内 HUD 是一串排好先后的块**：`hud.gd` 的 `LAYER_ORDER` 定上下层次，每块是一张子画布，用 `_layer(键, 签名, 绘制函数)` 登记。签名写 `null` 就每帧画，最安全；写了签名，就只在签名变化时重画。
   - 加一个 HUD 元素：放进合适的块，或者在 `LAYER_ORDER` 里插一个新键。先不写签名。
   - 想缓存：签名要写全这块读到的状态。连续变化的量用 `hud.qpx` 取整到 1/8 像素，动画进行中放 `g.t`。绘制时顺手写的状态（点击区域等）挪到登记的时候算。改了缓存块画的内容，要一起改它的签名（`hud_bars.gd` 的 `top_sig`、`minimap_bg_sig`，还有指挥台 `hud_v3.gd` 里各块自己的 `_…_sig`），不然画面会停在旧内容上。
   - 验收：同一局开、关 `--hudnocache`，截图应该逐像素相同。

## 4. 干员接口层（characters/op_api.gd）

干员脚本要碰外面的东西（找敌人、伤害、治疗、特效、飘字、绘制），一律走 `op_api.gd` 的方法，不直接调各模块。外面怎么拆、函数怎么改名，只改这一个文件。
公共状态（`g.ppos`、`g.enemies`、`g.stats`、`g.t`）和 `g.draw_*` 仍然直接用 `g`。
动作、帧条、技能阶段怎么走，见 [docs/108](108_operator_runtime_arch.md)；加新干员照 `.claude/skills/new-operator`。

**放技能时播哪套动作**：缺省播 `skill` 帧条，想换别的有两种办法。

- 写数据（推荐）：干员 JSON 的 `skills[i]` 加 `"anim": "attack"`，值必须是这名干员 `sprites` 里有的帧条名，写错会报。
- 写代码：重写 `skill_anim(i)` 按状态决定，或者 `start_skill(aim, idx, dur, fire_at, "attack")` 临时指定。普攻同理：`start_attack(aim, dur, fire_at, "attack_spin")`。
- 判断「是不是在放技能」看 `act_kind == "skill"`，不看 `act_anim`。`act_anim` 只是正在播的帧条。

**手动技能的钩子**：10-29 起三个技能都自动放，手动的只剩队长的终结技（`run/ult.gd`）。`character.gd` 里 `is_manual`、`manual_ready`、`manual_block_reason`、`press_manual`、`bot_wants_manual` 这一组还在，要把 `ult/on` 设成 0、JSON 里写了 `mode == "manual"`、又是队长，三样都满足才走得到。现在只有测试 `ulpianus_click` 这样跑，等乌尔比安的三技能定了再删（docs/465 §4 第二步）。

**对精英和 Boss 的伤害倍率**（干员 JSON 的 `base.vs_elite`，缺省 1）：

- `melee_hit` 和 `area_hit` 会自动乘。
- 干员自己推进的弹、持续伤害、直接调 `deal_damage` 的，不会自动乘，要自己乘 `vs_elite()`。加这个值之前，先看这名干员的伤害主要走哪条路。

**跑步和脚底对齐**：

- 新加画本体的路径要用 `foot_dx(st, flip)` 挪横向位置，不然跑停、转身时会横跳。
- 要拿队友站位就调 `squad.gd` 的 `_slot_offset(i)`，不要自己按 `g.facing` 左右翻，队长转身时站位是慢慢换边的。

## 5. 搬运工具 `tools/split_module.py`

按函数名把 `game.gd` 里的一组函数整段搬到新模块：自动给成员加 `g.`，把只有这些函数用的变量一起搬走，改掉各处的调用。先加 `--dry` 看报告，「不认识的标识符」要人看。用法在文件开头。

- 只认 `g.`、`game.`、`_g.` 开头的外部调用，别的变量名会列成「注意」，要手工改。
- 函数里叫 `g` 的局部变量会改名成 `g_item`。
- `_draw`、`_process`、`_input` 要留在 `game.gd`，搬走后原处写一行转发。

## 6. 搬代码怎么验证

搬文件和改内容不放在同一个提交里。验证用哪几样，见 docs/465 §4 开头：同种子对局逐行相同（`tools/trace_base.py`）、开着画面再比一次、定点截图逐像素相同、快检。

## 7. 敌人字典字段

敌人是一个字典，出生时 `run/spawner.gd new_enemy()` 给 78 个字段，别的字段由各处后加。三道检查：

- `check_enemy()`：测试运行时，每个加入 `g.enemies` 的字典必须带齐出生的字段，缺了就报错。自己拼敌人字典时先走 `spawn_enemy()`，或者加入之后调一次 `check_enemy(e, "来源")`。
- `tools/arch_lint.py` 的「敌人字段」：新加的字段名要登记一句意思，写法见 spec/code.md §4。读了却没有任何地方写过的也会报，多半是名字拼错。
- Boss 专属字段只加在 Boss 身上。所有敌人都要读的，加进 `new_enemy`。

## 8. 敌人画法缓存的约定（docs/50 §9.9）

`render/world.gd` 的 `draw_enemy` 会记住普通怪「现在用哪张图、多大、什么颜色」（`e.dc`），状态没变就不重算。
**新加或改动会影响敌人样子的状态时（新的蓄力计时、染色、换帧条的条件……），必须二选一：**

1. 在 `_dc_ok(e)` 里排除这种状态，处于这个状态的敌人整只走原来的 `_draw_enemy_full`。一直在变的状态（脉动、鼓胀、按计时换帧）用这一条。
2. 把它加进签名（`draw_enemy` 里 `e.dc[0..7]` 的比较和 `_dc_compute` 的返回值）。只有几档的状态（开关、档位）用这一条。

只改 `_draw_enemy_full` 里的画法、不加新状态时，缓存那边**不会**自动跟着变。`_dc_compute` 是照着原路径另写的一份，普通怪会走到的那几段（选帧条、底色、缩放、锚点）要两边一起改。

改完跑快检：冒烟局带 `--dccheck`，两边画得不一样就报「画法缓存自检」失败。临时排查可以用 `--bal=fx/enemy_draw_cache=0` 全走原路径。

## 9. 加一样东西从哪儿下手

| 要加 | 照哪份清单 | 现在大约改几处 |
|---|---|---|
| 干员 | `.claude/skills/new-operator`，做完跑 `tools/new_op_check.py <id>` | 只用现成积木 1 个数据文件；带专属特效和终结技 23–33 处 |
| 怪物、Boss | `.claude/skills/new-enemy` | 普通怪 3 处数据；Boss 约 20 处 |
| 藏品 | `themes/<id>/data/relics.json` 和 `relic_effects.json`，效果词在 `relic_fx.gd` | 2 处数据，另要一张图标 |
| 危机合约条目 | `screens/contract_data.gd` | 1–4 处 |
| 主题机制 | 新文件继承 `core/theme_mechanic.gd`，`theme.json` 的 `mechanics` 加一行 | 2 处 |
| 全屏界面 | §3 第 4 条 | 4–5 个文件 8–10 处 |

漏了会静静出错的几处，docs/465 §2.6 列着，其中一部分要等第四步把名单改成数据才能根治。
