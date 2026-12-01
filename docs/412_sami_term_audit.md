# 412 萨米主题玩家可见文本里的水月专属名词：审计（11-25）

> 用户 11-25 指出「大群」是水月肉鸽限定名词，不能用在萨米上（经协调人转达）。
> - **「大群」的替换**：萨米原作没有对应叫法。PRTS 萨米页面的关卡名 / 机制名里没有成群敌人的专名；「大群所向」是水月关卡，「兽群」在 PRTS 导航里属于别的主题，归属不确定。所以统一换中性描述「**敌群**」（如「敌群来袭」「接下来 n 次敌群来袭」）。本文下表里子代理建议的「兽群」作废，以「敌群」为准。
> - **A 节（萨米自己的文件）**：A2–A4 已在分支 `claude/sami-terms` 改掉（见文末）；A1 是结构问题，要建萨米自己的事件 / 藏品 / 指南 / 引导 / 蚀刻章表。
> - **B / C 节**：公用代码，要按主题替换文案、并按「主题有没有这个机制」隐藏灯火 / 灯油 / 黑潮等界面。这要动公用代码，而且水月 theme_parity 必须零差异，所以不在本批顺手改，按文末「建议实现方式」另开单子。


- 分支：`claude/sami-enemy-data`（5e0c110c6），只读审计，没有改任何文件
- 范围：game/scripts/**、game/data/**、game/themes/sami/**，另加萨米 theme.json 借用的 game/themes/deep_sea/data/* 文件
- 不算误用：诡意行商 / 紧急作战 / 不期而遇 / 失与得 / 先行一步 / 得偿所愿 / 安全的角落；干员原作技能和档案原文
- 「可达」怎么判：萨米局（`--theme=sami` / Toy 萨米包）里这段代码会不会跑到、文字会不会画出来。依据见各行理由

## 0. 根因（先读）

1. **萨米 theme.json 把大半玩家文本表指回水月**：`events_v2`、`relics`、`relic_effects`、`guide`、`onboard`、`lore`、`medals`（还有 `enemy_pixels` / `enemy_redraw`）都指向 `res://themes/deep_sea/data/…`。所以萨米局里的不期而遇、藏品、局内指南、新手引导、蚀刻章，全是水月的原文。
2. **灯火是「数值冻结」，界面没有关**：`game.gd:120/193` 在没有 lamp 机制时把 `g.lamp` 钉在 `LAMP_NEUTRAL = 50`。用 `has_lamp` 判断的只有 `world.gd:245`（照亮半径）和 `combat.gd:998`（照亮增伤）两处。HUD 灯火条、「灯火摇曳」状态、属性面板、灯油掉落、商人卖的灯油、灯油补给卡、安全的角落「添加燃料」都照常出现。其中「照亮范围内敌人受伤 +25%」在萨米里实际不生效，属于误导文字。
3. **黑潮的界面绑在 `g.zone_state` 上**：萨米 `mech_cold.gd` 复用了 `g.zone_state / zone_r`，所以公用 HUD 里的「黑潮将至 / 身处黑潮！」会和萨米自己的「风雪将至」横幅同时出现。
4. **大群 / 威胁横幅是公用代码**：萨米 waves_full 有 `horde_every / horde / horde_mix` 和 6 个威胁等级，水月横幅文字原样显示。
5. **难度三档写死在 data.gd**：`DIFF_PRESETS` 的「深潮」和带「灯火 / 大群」的说明经 `D.tier_name()` 显示在选难度页、HUD 威胁标签、结算和属性面板。

萨米原作对应词主要出自 docs/390（来源是 PRTS「探索者的银凇止境」页）：难度「挑战自然」（PRTS 扩展难度）、失败结局「风雪蔽目」、资源「希望 / 抗干扰指数 / 坍缩值」、密文板、宝箱「巨壳藤蔓」（会拟态成宝箱）。萨米本作已经在用的词：mech_cold 的「风雪将至 / 风雪再起」。

---

## A. 萨米自己的文件（game/themes/sami）—— 4 条

| # | 文件:行号 | 原文（截短） | 涉及名词 | 萨米下是否可达 | 建议萨米改写 |
|---|---|---|---|---|---|
| A1 | themes/sami/theme.json:7–21 | `"events_v2": "res://themes/deep_sea/data/events_v2.json"` 等 | 整表借水月（事件 / 藏品 / 指南 / 引导 / 档案 / 蚀刻章） | 可达：ThemePack.path / load_merged 按这里取 | 结构问题，不是一句文案。萨米要有自己的 events_v2 / relics / relic_effects / guide / onboard / medals，或者至少按 §实现方式 加一张文案覆盖表。B 节里 deep_sea 数据文件的各行都是从这里传进来的 |
| A2 | themes/sami/mech/mech_totem.gd:286 | `接下来 %d 次大群` | 大群 | 可达：密文板「时机」说明文字（_ttext） | 「接下来 %d 次兽群来袭」（本作拟；萨米敌人是裂兽 / 角兽，不是海嗣） |
| A3 | themes/sami/data/enemies.json:446 | `裂兽群的领头，只随大群出现。` | 大群 | 可达：gallery.gd:377 读 `gallery`，没有就读 `desc`；这一条只有 desc | 「裂兽群的领头，只随兽群来袭出现。」 |
| A4 | themes/sami/data/mechanics.json:1023 | `接下来 n 次大群（每次从预警起最多…` | 大群 | 不确定：像是 timings 说明表，mech_totem 用自己的 `_ttext` 拼字；以后改成读这张表就会显示 | 与 A2 一起改成「兽群来袭」 |

> 萨米 Boss 已经**不借** archon.gd：enemies.json 里 11 个 `role: boss` 的 `script` 全是 `sami/*`（blade / will / shaman / vine / lead / cresson / twin）。`_script_ph` 里写的「借蔑视体 archon.gd」是过期注释。sami/*.gd 里没有水月名词。archon.gd 里的招式名「蚀潮吐息 / 裂潮」在萨米下不可达。

---

## B. 公用代码 / 数据，在萨米下可达 —— 104 条

### B-1 难度（选难度页 / HUD / 结算 / 属性面板）

| # | 文件:行号 | 原文（截短） | 涉及名词 | 萨米下是否可达 | 建议萨米改写 |
|---|---|---|---|---|---|
| B1 | scripts/data.gd:87 | `{"name": "深潮", "short": "深潮", "en": "DEEP TIDE"…` | 深潮（潮） | 可达：选难度页；`D.tier_name()` 还会进 hud_bars.gd:248、hud_v2.gd:272/284、result.gd:266、stats_panel.gd:93/364/748 | 萨米原作难度体系叫「挑战自然」（PRTS 扩展难度，docs/390 §1）。三档名建议本作拟，例如「常规 / 高压 / 凛冬」，英文 WINTERFALL 别和结局二撞名，可用 HARSH WINTER |
| B2 | scripts/data.gd:84 | `…招式预警缩短 15%；受击时灯火损失 +30%。` | 灯火 | 可达：高压档说明 | 删掉灯火一句；萨米对应的规则写进来以后再补（如「坍缩值初始 +1」，按 mechanics.json levelInfo 定） |
| B3 | scripts/data.gd:87（desc） | `…大群 +60%，Boss 在场时照常来袭；…受击时灯火损失 +60%。` | 大群、灯火 | 可达：深潮档说明 | 「兽群规模 +60%，Boss 在场时兽群照常来袭」；删灯火一句 |
| B4 | scripts/data.gd:157 | `受击时灯火损失 +%d%%` / `灯油掉落 -%d%%` | 灯火、灯油 | 可达：difficulty_screen.gd:37 `D.dmod_lines()` 逐条列修正项，高压 / 深潮的潮位表含 lamp_hit / oil_drop | 无灯火主题跳过这两键（按机制过滤，不只是改字） |
| B5 | scripts/data.gd:158 | `大群规模 +%d%%` | 大群 | 可达：同上（horde 键） | 「兽群规模 +%d%%」 |
| B6 | scripts/data.gd:159 | `Boss 在场时大群照常来袭` / `溟痕伤害 +%d%%` / `神经损伤累积 +%d%%` | 大群、溟痕、神经损伤 | 可达：horde_in_boss 必显；mire_dmg / nerve_rate 只有修正表含这两键时才显示 | 「Boss 在场时兽群照常来袭」；溟痕 / 神经两行在无 mire 主题跳过 |
| B7 | scripts/screens/difficulty_screen.gd:157 | `海域剖面` | 海域 | 可达 | 「地形剖面」/「雪原剖面」（本作拟） |
| B8 | scripts/screens/difficulty_screen.gd:158 | `["海面 / SURFACE","深水 / DEEP WATER","海渊 / ABYSS"]` | 海面 / 深水 / 海渊 | 可达；旁边的 difficulty_ocean.gd 画的也是海水剖面（画面，不在本表） | 萨米层名可借原作区域：「初霜湖泽 / 昧明冻土 / 无瑕花园」（PRTS 区域，docs/390 §1），或中性「浅层 / 深处 / 尽头」 |
| B9 | scripts/screens/difficulty_screen.gd:162 | `Boss 在场时大群照常来袭。` | 大群 | 可达：第 3 档提示 | 「Boss 在场时兽群照常来袭。」 |

### B-2 局内 HUD / 横幅 / 飘字

| # | 文件:行号 | 原文（截短） | 涉及名词 | 萨米下是否可达 | 建议萨米改写 |
|---|---|---|---|---|---|
| B10 | scripts/screens/hud_bars.gd:85 | `UI.tab(…"灯火"…)` + 数值 `50 / 100` | 灯火 | 可达：draw_top_left 没有 has_lamp 判断，萨米左上一直挂着「灯火 50」 | 无灯火主题整块不画（或换成萨米资源，如「希望」，原作资源名见 docs/390） |
| B11 | scripts/screens/hud_bars.gd:180 | `灯火摇曳 · 照亮范围内敌人受伤 +%d%%` | 灯火 | 可达：lamp 恒 50 落在 30–70 档；萨米 combat.gd:998 不加这份增伤，文字是假的 | 无灯火主题不画 draw_lamp_strip |
| B12 | scripts/screens/hud_v2.gd:215 | `["灯火摇曳", …]`（lamp_item 状态行首项） | 灯火 | 可达：HudV2 开时状态行最前面；hud_v3.gd:413 和 stats_panel.gd:777 也取它 | lamp_item 在无灯火主题返回空，调用方跳过 |
| B13 | scripts/screens/hud_v3.gd:392/394 | `"灯火"`（指挥台灯火行） | 灯火 | 可达：HudV3 开时 | 同 B10 |
| B14 | scripts/screens/hud_bars.gd:589 | `items.append(["黑潮", …])` | 黑潮 | 可达：条件是 `g.zone_state != 0` 且在圈外，萨米 mech_cold 用的就是 zone_state | 「风雪」（与 mech_cold 的「风雪将至」一致） |
| B15 | scripts/screens/hud_banners.gd:455 | `身处黑潮！返回安全区` | 黑潮 | 可达：同上，圈外大字 | 「身处风雪！返回安全区」 |
| B16 | scripts/screens/hud_banners.gd:460 | `黑潮将至  %d` | 黑潮 | 可达：zone_state == 1，和 mech_cold 的「风雪将至」横幅重复 | 「风雪将至  %d」 |
| B17 | scripts/screens/hud.gd:465 | `海嗣注意到了你的存在……` / `海嗣自四方合围而来……` | 海嗣 | 可达：萨米有 horde（分股合围 / 围猎都走这句） | 「裂兽注意到了你的存在……」/「兽群自四方合围而来……」（本作拟；萨米敌人含裂兽 / 角兽 / 人形，也可以用中性的「敌群」） |
| B18 | scripts/screens/hud.gd:465 | `"大 群 来 袭"` | 大群 | 可达：大群来袭横幅 | 「兽 群 来 袭」 |
| B19 | scripts/run/spawner.gd:444 | `威胁上升 · %s —— 新的海嗣浮现` | 海嗣 | 可达：萨米 waves_full 有 6 个威胁等级（初霜湖泽…） | 「威胁上升 · %s —— 新的敌人出没」 |
| B20 | scripts/game.gd:1433 | `深海的潮水正在涌来……` | 深海、潮 | 可达：每局开场横幅 | 「风雪正在聚拢……」（本作拟） |
| B21 | scripts/run/victory_flow.gd:40 | `深海中的威胁已消散` | 深海 | 可达：没有终局演出时的胜利横幅 | 「雪原上的威胁已平息」 |
| B22 | scripts/endings.gd:505 | `紧急作战：精英小队来袭 · %s` → `"潮盾"` | 潮盾 | 可达：萨米 cross_deck 的 elite 权重 20，词缀二选一（甲壳 / 潮盾） | 「冰盾」/「霜甲」（本作拟），或词缀名进主题表 |
| B23 | scripts/endings.gd:467 | `添加燃料` / `灯火 +%d` | 灯火 | 可达：安全的角落 rest:1，萨米 cross_deck rest 权重 20 | 换成萨米有效的选项（如坍缩值 −1、希望 +1），不能只改字，否则选了等于白选 |
| B24 | scripts/endings.gd:616 | `chips.append(["灯火 %+d" …])` | 灯火 | 可达：借用的 events_v2 选项带 light 时出标签 | 跟着事件表换主题；无灯火主题不出该标签 |
| B25 | scripts/endings.gd:1205 | `灯火 %+d`（飘字） | 灯火 | 可达：事件 / 结局线给灯火时 | 同上 |
| B26 | scripts/run/pickups.gd:284 | `灯火 +%d`（拾灯油飘字） | 灯火、灯油 | 可达：combat.gd:967/1235/1332/1379 掉灯油都没看 has_lamp（waves_full.json:608 已经写了「萨米进局仍会掉灯油」） | 无灯火主题不掉灯油；Boss 卡点改掉「回复 + 坍缩值 −1」（waves_full 已定） |
| B27 | scripts/run/shop.gd:167 | `{"kind": "oil", … "name": "灯油"…}` | 灯油 | 可达：商人每次都上架 | 无灯火主题不上架（或换萨米商品） |
| B28 | scripts/run/shop.gd:176 | `灯火 +%d`（灯油说明） | 灯火 | 可达 | 同上 |
| B29 | scripts/screens/shop_screen.gd:55 | `灯火暗下来之前，把源石锭花掉吧。` | 灯火 | 可达：商人随机台词 | 「风雪封路之前，把源石锭花掉吧。」 |
| B30 | scripts/screens/shop_screen.gd:55 | `深海里什么都能换，只要你出得起价。` | 深海 | 可达 | 「雪原上什么都能换，只要你出得起价。」 |
| B31 | scripts/screens/shop_screen.gd:55 | `都是从沉船里捞上来的，保真。` | 沉船（水月场景） | 可达 | 「都是从冰层底下刨出来的，保真。」 |
| B32 | scripts/screens/shop_screen.gd:217 | `cn_s = "灯火"`（灯油卡标签） | 灯火 | 可达（同 B27） | 随 B27 |
| B33 | scripts/screens/shop_screen.gd:228 | `深海馈赠`（遭诅藏品标签） | 深海 | 可达：shop.gd:161 卖【遭诅】藏品时 deep: true | 「雪境馈赠」或中性「遭诅馈赠」 |
| B34 | data/cards.json:284–285 | `"name": "灯油补给", "desc": "灯火 +30"` | 灯油、灯火 | 可达：fillers 里这条没写 pool:false，doctor.filler_cards() 会发 | 无灯火主题从 filler 池去掉 |
| B35 | scripts/data.gd:265 | `两架各回复 2.5% 最大生命…治疗时清除神经损伤` | 神经损伤 | 可达：援护无人机升级说明（不分主题） | 「…治疗时清除负面状态」，或无 nerve 主题只写前半句 |

### B-3 属性面板 / 局终统计

| # | 文件:行号 | 原文（截短） | 涉及名词 | 萨米下是否可达 | 建议萨米改写 |
|---|---|---|---|---|---|
| B36 | scripts/screens/stats_panel.gd:125–132 | `"灯火"` 条 + `["受击灯火损失", …]`、`["照亮范围", …]` | 灯火 | 可达：TAB 属性面板（旧版） | 无灯火主题不画这一条和这两行 |
| B37 | scripts/screens/stats_panel.gd:397–403 | 同上（另一版式） | 灯火 | 可达 | 同上 |
| B38 | scripts/screens/stats_panel.gd:777–786 | `"灯火"` + lamp_item + `受击灯火损失` | 灯火 | 可达（V3 面板） | 同上 |
| B39 | scripts/screens/stats_panel.gd:1196–1202 | 同上 | 灯火 | 可达 | 同上 |
| B40 | scripts/run/run_stats.gd:339 | `{"label": "通明时长", …}` | 灯火档名「通明」 | 可达：局终作战记录每局都写，萨米固定 0% | 无灯火主题不写这一项 |

### B-4 启动 / 载入 / 标题 / 新手教程 / 指南

| # | 文件:行号 | 原文（截短） | 涉及名词 | 萨米下是否可达 | 建议萨米改写 |
|---|---|---|---|---|---|
| B41 | scripts/screens/loading_tips.gd:7 | `「大群来袭」前 3 秒有紫色预警。包围圈总留…` | 大群 | 可达：进局载入页和启动页共用（tools/web/loader.js 抄了同一批，也要改） | 「「兽群来袭」前 3 秒有紫色预警。…」 |
| B42 | scripts/screens/loading_tips.gd:9 | `灯火只在受击时损失，拾取灯油补充。…` | 灯火、灯油 | 可达 | 萨米换一条萨米机制提示（坍缩值 / 寒冷） |
| B43 | scripts/screens/loading_tips.gd:11 | `…看到「黑潮将至」就往白色虚线圈里走。` | 黑潮 | 可达 | 「…看到「风雪将至」就往白色虚线圈里走。」 |
| B44 | scripts/screens/loading_tips.gd:12 | `伪装成补给箱的箱形恐鱼会现形扑来…` | 箱形恐鱼（水月敌人） | 可达；萨米没有 mimic（spawner.gd:1318 判 `D.ENEMIES.has("mimic")`），提示和实际不符 | 删掉；萨米宝箱拟态敌人以后做了再写「巨壳藤蔓」（PRTS 宝箱，docs/390 §1） |
| B45 | scripts/screens/loading_tips.gd:15 | `紫黑色的溟痕会减速、持续造成伤害，并累积神经损伤。` | 溟痕、神经损伤 | 可达 | 删掉，换寒冷 / 冻结提示 |
| B46 | data/boot_order.json:18（boot_operator_order.json:60 同） | `"海嗣"` → 启动页显示「读取 · 海嗣」 | 海嗣 | 可达：boot_screen.gd:323/440，启动页早于主题选择 | 「敌人」（中性；启动页不分主题） |
| B47 | scripts/title.gd:1162 | `读取干员与海嗣形象` | 海嗣 | 可达：标题页预热提示 | 「读取干员与敌人形象」 |
| B48 | scripts/title.gd:1286 | `编队、灯火、溟痕、指挥、藏品、商人：见开局指南` | 灯火、溟痕 | 可达：标题页指南底栏 | 按主题拼：萨米「编队、坍缩值、寒冷、指挥、藏品、商人…」 |
| B49 | scripts/screens/intro.gd:578 | `_lbl(x0, -62, "灯火", …)` | 灯火 | 可达：新手教程分页（INTRO）不分主题 | 无灯火主题这一页去掉灯火示意 |
| B50 | scripts/screens/intro.gd:598 | `_lbl(86, 136, "溟痕")` | 溟痕 | 可达：同上 | 萨米换成风雪圈示意 |
| B51 | scripts/screens/intro.gd:634 | `_lbl(lx0, -6, "灯火", …)` | 灯火 | 可达 | 同 B49 |
| B52 | scripts/screens/tour.gd:80–81 | `生命与灯火` / `…灯火受击时下降…点燃引航灯标补充。` | 灯火、灯油、灯标 | 可达：intro.gd:184 `g.tour.start()` | 萨米只讲「生命」，或换成萨米资源 |
| B53 | data/onboard.json:57 | `小队、灯火、指挥都讲完了，其余内容…` | 灯火 | 可达：演示局结尾 drill_end | 「小队、指挥都讲完了…」，主题部分进主题表 |
| B54 | themes/deep_sea/data/onboard.json:5–9 | 卡片 lamp：`灯火` / `受击会损失灯火…拾取灯油补充。` | 灯火、灯油 | 可达：萨米 onboard 指向这份；drill / drill_vet 里有 "lamp" | 萨米 onboard.json 自己写 drill，去掉 lamp |
| B55 | themes/deep_sea/data/onboard.json:14 | 卡片 beacon：`…圈内溟痕退散，灯火 +5…` | 溟痕、灯火、灯标 | 可达：drill 里有 "beacon"（萨米没有灯标，演示步可能卡住或空转，需实测） | 去掉 |
| B56 | themes/deep_sea/data/onboard.json:27 | final：`最终 Boss 登场后不再刷新其他海嗣…` | 海嗣 | 可达：tips 里有 "final"，萨米有最终 Boss | 「…不再刷新其他敌人…」 |
| B57 | scripts/screens/onboard_demos.gd:287/299 | `灯火 +50` / `灯火`（lamp 卡演示动画） | 灯火 | 可达：随 B54 | 随 B54 去掉 |
| B58 | scripts/screens/onboard_demos.gd:601–604 | `灯火 +5` / `溟痕退散 · 灯标庇护 30 秒` / `溟痕退散` | 灯火、溟痕、灯标 | 可达：随 B55 | 随 B55 去掉 |
| B59 | data/guide.json:25 | `…左边是生命、灯火、冲刺…` | 灯火 | 可达：局内指南共享部分 | 按主题：「左边是生命、冲刺」 |
| B60 | data/guide.json:26 | `灯火｜生命下面的金色长条…` | 灯火 | 可达 | 萨米不显示这条 |
| B61 | data/guide.json:41 | `购买｜…藏品、急救包与灯油。` | 灯油 | 可达 | 「…藏品与急救包。」 |
| B62 | data/guide.json:61 | `…普通海嗣照常刷新…` | 海嗣 | 可达 | 「…普通敌人照常刷新…」 |
| B63 | data/guide.json:62 | `…登场后不再刷新其他海嗣…` | 海嗣 | 可达 | 「…其他敌人…」 |
| B64 | themes/deep_sea/data/guide.json:7 | `"title": "生命与灯火"` | 灯火 | 可达：萨米 guide 指向这份 | 萨米 guide.json：「生命与寒冷」 |
| B65 | themes/deep_sea/data/guide.json:11 | `灯火｜受击时损失，拾取灯油补充…` | 灯火、灯油 | 可达 | 换成寒冷 / 冻结说明（PRTS 术语释义「寒冷 / 冻结」，mechanics.json cold 段） |
| B66 | themes/deep_sea/data/guide.json:12 | `溟痕｜…点燃引航灯标才能净化。` | 溟痕、灯标 | 可达 | 删掉，换坍缩值 / 国度说明 |
| B67 | themes/deep_sea/data/guide.json:16 | `通明｜灯火 ≥ 70…海嗣移速与接触伤害…` | 灯火、海嗣 | 可达 | 删掉 |
| B68 | themes/deep_sea/data/guide.json:17 | `照亮｜范围半径…随灯火变化…` | 灯火 | 可达 | 删掉 |
| B69 | themes/deep_sea/data/guide.json:18 | `黑潮｜2:30 起安全区分 4 轮收缩…「黑潮将至」…` | 黑潮 | 可达 | 「风雪｜…圈外寒冷累积，满了冻结；看到「风雪将至」…」 |

### B-5 图鉴 / 蚀刻章 / 分享卡

| # | 文件:行号 | 原文（截短） | 涉及名词 | 萨米下是否可达 | 建议萨米改写 |
|---|---|---|---|---|---|
| B70 | scripts/gallery.gd:447 | 条目「灯油」：`补充灯火。灯火分三档：通明…` | 灯油、灯火 | 可达：图鉴「道具」页不分主题 | 无灯火主题不收录 |
| B71 | scripts/gallery.gd:448 | 源石锭：`精英、Boss 与箱形恐鱼会掉落…` | 箱形恐鱼 | 可达 | 「精英与 Boss 会掉落…」 |
| B72 | scripts/gallery.gd:449 | 磁铁：`…吸取全场的经验结晶、灯油与源石锭…` | 灯油 | 可达 | 「…经验结晶与源石锭…」 |
| B73 | scripts/gallery.gd:451 | 补给箱：`…其中一部分是伪装的箱形恐鱼。` | 箱形恐鱼 | 可达 | 删后半句 |
| B74 | scripts/gallery.gd:452–453 | 场景：`沉船碎片` / `海底岩脊` / `海底山峰` / `溟痕` / `引航灯标` | 沉船、海底、溟痕、灯标 | 可达：只看 A.tex(…) 有没有贴图，水月贴图一直在 | 场景条目改读主题清单；萨米只列自己的景物 |
| B75 | scripts/gallery.gd:456 | `地面上周期性出现…溟痕…神经损伤…` / `仿照伊比利亚灯塔…引航灯标…` | 溟痕、神经损伤、灯标、伊比利亚 | 可达（随 B74） | 随 B74 去掉 |
| B76 | scripts/gallery.gd:457 | 商人：`…交易：藏品、回复、灯油与刷新。` | 灯油 | 可达 | 「…藏品、回复与刷新。」 |
| B77 | scripts/gallery.gd:586 | 博士 chips：`["随行", "指挥", "排异"]` | 排异（水月排异反应） | 可达：图鉴博士条目固定标签 | 无排异主题去掉「排异」 |
| B78 | scripts/gallery.gd:588 | 博士介绍：`…灯火照亮的是队长身边，队长受击时灯火熄灭一截…排异反应…` | 灯火、排异 | 可达 | 灯火 / 排异两句按主题拼 |
| B79 | themes/deep_sea/data/medals.json:3 | `"set_name": "深蓝之下"` | 深蓝 | 可达：萨米 medals 指向这份，蚀刻章页标题（medals_ui.gd:389 的缺省值也是这四个字） | 萨米蚀刻章套组要自己的名字（本作拟，例如「银凇之上」） |
| B80 | themes/deep_sea/data/medals.json:6 | `深蓝之下` / `获得「深蓝之下」套组中的其余 8 枚…` | 深蓝 | 可达 | 随 B79 |
| B81 | themes/deep_sea/data/medals.json:10 | `深蓝之树` / `达成结局「如星空般深蓝」。` | 深蓝之树 | 可达：会显示，但萨米下拿不到 | 萨米结局章（越过群山等，docs/390 §2） |
| B82 | themes/deep_sea/data/medals.json:12 | `海中拾遗` | 海 | 可达 | 「雪中拾遗」（本作拟） |
| B83 | themes/deep_sea/data/medals.json:14 | `初识深蓝` | 深蓝 | 可达 | 中性「初识认知」，或萨米味名字 |
| B84 | scripts/screens/share_card.gd:92 + core/toy_support.gd:144 | 分享卡框名 `"深海"` | 深海 | 可达：分享卡框选择 / Toy 分享框名 | 萨米框「雪原」（本作拟） |

### B-6 借水月的不期而遇（themes/deep_sea/data/events_v2.json，经 A1 进萨米）

萨米 cross_deck 有 incident 15 / wish 25 / fog 10 等权重，节点卡从这份表抽。

| # | 行号 | 原文（截短） | 涉及名词 | 可达 | 建议 |
|---|---|---|---|---|---|
| B85 | :42 | `…罗德岛驻伊比利亚的总负责人郁金香…` | 伊比利亚、郁金香（水月 NPC） | 可达 | 萨米事件表整体另写（PRTS 萨米「事件节点」各节有原作事件，按 docs/76 §4 转述）；临时办法是从萨米池里剔掉 |
| B86 | :228 | `一位阿戈尔人捧着一件监测洋流的仪器…` | 阿戈尔、洋流 | 可达 | 同上 |
| B87 | :277 | `你从恐鱼群里救下一个…伊比利亚人…深海教徒。` | 恐鱼、伊比利亚、深海教徒 | 可达 | 同上 |
| B88 | :359 | `一位阿戈尔人…审判庭留下的装备…` | 阿戈尔、审判庭 | 可达 | 同上 |
| B89 | :395 | `…阿戈尔已经没有猎人了…` | 阿戈尔（深海猎人） | 可达 | 同上 |
| B90 | :475 | `一队伊比利亚教士…恐鱼…火焰能杀死所有海嗣。` | 伊比利亚、恐鱼、海嗣 | 可达 | 同上 |
| B91 | :503 | `"desc": "灯火 +15"` | 灯火 | 可达 | 同上 |
| B92 | :564 | `审判庭把苦修仪式和重体力活绑在了一起…` | 审判庭 | 可达 | 同上 |
| B93 | :623 | `迷雾把你送进一艘沉船的残骸…一群同胞…` | 沉船、同胞（海嗣视角） | 可达 | 同上 |
| B94 | :662 / :668 | `神经损伤累积 +25%，全队技力回复 +8%` | 神经损伤 | 可达 | 同上（萨米下等于白送技力回复） |
| B95 | :692 | `你混进了一处深海教徒的聚居地。恐鱼和人…` | 深海教徒、恐鱼 | 可达 | 同上 |
| B96 | :726 / :777 | `"desc": "灯火 +20"` | 灯火 | 可达 | 同上 |
| B97 | :734 / :785 | `"label": "喂食水池边的溟痕"` | 溟痕 | 可达 | 同上 |
| B98 | :819 | `…一位要回伊比利亚的教士…` | 伊比利亚 | 可达 | 同上 |
| B99 | :866 / :873 | `海嗣学者` / `一位老阿戈尔人在用恐鱼的尸体…研究海嗣的科学院…` | 海嗣、阿戈尔、恐鱼 | 可达 | 同上 |

### B-7 借水月的藏品（relics.json / relic_effects.json，经 A1 进萨米）与配套飘字

relic_db.gd:62 显示 `name` 和 relic_effects 的 `desc`（缺 desc 时用 `adapt`）。`original` 字段不显示。

| # | 文件:行号 | 原文（截短） | 涉及名词 | 可达 | 建议 |
|---|---|---|---|---|---|
| B100 | relics.json:559 / 2659 / 2755 / 2839 / 2911 / 2923 / 2995 / 3007 | 藏品名 `恐鱼干` `深蓝之心` `“审判庭之火”` `“分浪”` `深蓝回忆` `深蓝之树` `凝固灯油` `崇圣灯油` | 恐鱼、深蓝、审判庭、灯油 | 可达（进不进池要看各条 gating；深蓝线几件写着「只在走深蓝线时出现」） | 萨米藏品表自己做（原作萨米收藏品，PRTS）；临时办法是萨米池排除水月专属藏品 |
| B101 | relic_effects.json（灯火类 14 条）:539 / 553 / 568 / 3747 / 3759 / 3944 / 3956 / 4381 / 4423 / 4437 / 4452 / 4465 / 4479 / 4576 | `灯火低于 40 时…` `…灯火 +4` `引航灯标出现间隔…` `灯油回复的灯火 +25%` `受击与黑潮导致的灯火流失 -40%` 等 | 灯火、灯油、灯标、黑潮 | 可达（同上）；萨米下效果全部失效，是死卡 | 无灯火主题把 lamp / beacon 类藏品移出池子 |
| B102 | relic_effects.json（神经 / 海嗣 / 恐鱼类 9 条）:463 / 1237 / 1276 / 1618 / 2361 / 2998 / 3579 / 4030 / 4301 | `…钥匙用完前不会遇到箱形恐鱼` `…侵蚀与神经损伤 -30%` `（海嗣弹幕、水柱…）` `…海嗣生命与造成的伤害 +10%` | 神经损伤、海嗣、箱形恐鱼 | 可达 | 「海嗣」改「敌人」；箱形恐鱼半句删掉；纯神经类移出萨米池 |
| B103 | relic_effects.json（排异 / 深蓝线 5 条）:3697 / 3728 / 3968 / 3984 / 4739 | `解除一个排异反应…走深蓝线…` `深蓝之心线的起点` `一次排异反应；海嗣更快进化。走向结局三` | 排异、深蓝、海嗣 | 不确定偏可达：带 gating，萨米结局线不同，可能进不了池 | 萨米池排除 |
| B104 | scripts/relic_fx.gd:544 / 792 / 854 / 1551 | `灯火 %+d` / `深蓝之树 · 灯火 +%d` / `%s · 灯火 +%d` / `聚火源石虫 · 灯火 +%d` | 灯火、深蓝之树 | 可达（拿到对应藏品时）。lamp 被钉住，飘字照出 | 随藏品移出；或在无灯火主题跳过飘字 |

---

## C. 不确定 —— 12 条

| # | 文件:行号 | 原文（截短） | 涉及名词 | 为什么不确定 | 建议 |
|---|---|---|---|---|---|
| C1 | scripts/characters/operator_defs.gd:227 | `CLEANSE_ORDER := ["侵蚀", "神经损伤", …]` → 选人页 / 招募卡「净化：侵蚀 · 神经损伤」 | 神经损伤 | 会显示。但神经损伤在原作是通用元素损伤，算不算水月专属需要用户定；萨米下没有任何神经来源 | 无 nerve 来源的主题从净化列表里去掉这一项 |
| C2 | data/ult_text.json:29 | 凯尔希连携 `…清除神经损伤` / trigger `…或神经损伤达到 80%` | 神经损伤 | 本作写的干员文案（不是原作原文），带凯尔希就会显示 | 按主题把触发条件只写「生命低于 40%」 |
| C3 | data/ult_text.json:109–110 | 流明连携 `凡人之灯`：`光弹清除…神经损伤，灯火回复…` / trigger `…或灯火暗淡` | 神经损伤、灯火 | 同上；而且萨米下灯火不会暗淡，触发条件只剩一半 | 主题覆盖：萨米版写清寒冷等 |
| C4 | data/lore.json:19 | medic：`罗德岛的医疗干员。在深海里也不放下…` | 深海 | 通用职业条目，没查到现在有没有入口显示 | 「…在前线也不放下…」 |
| C5 | data/lore.json:22 | support：`…以减速力场拖慢潮水…骚扰试图靠近的海嗣。` | 潮水、海嗣 | 同上 | 「…拖慢敌群…试图靠近的敌人」 |
| C6 | scripts/screens/tour.gd:25 | tip lamp：`灯火低于 30 时…海嗣更强；拾取灯油或点燃引航灯标补充。` | 灯火、海嗣、灯标 | onboard tips 里有 "lamp"；触发条件大概是灯火变化，萨米下灯火不动，可能不触发 | 无灯火主题从 tips 去掉 |
| C7 | themes/deep_sea/data/onboard.json:18–22 | mire 卡：`溟痕会减速并持续造成伤害…引航灯标…` | 溟痕、灯标 | tips 末项；萨米没有 mire，应该不触发 | 萨米 onboard 去掉 |
| C8 | scripts/screens/share_card.gd:516 | `一起潜入深海` | 深海 | 只有没二维码时（itch / 桌面版）才显示；萨米 Toy 包有二维码，但萨米桌面 / itch 包会显示 | 「一起越过群山」（借结局一名，PRTS） |
| C9 | scripts/characters/character.gd:563 | `%s「%s」海嗣化：技能强度 +40%%…` | 海嗣 | 排异反应结果，要拿到深蓝线藏品才触发（见 B103） | 萨米池排除排异藏品，这句自然不出 |
| C10 | scripts/relic_fx.gd:547 / 609 / 906 + render/vfx.gd:930 + screens/result.gd:398 | `排异反应：%s` / `排异反应解除 ×%d` / `排异反应` / `·排异` | 排异 | 同 C9 | 同 C9 |
| C11 | themes/sami/data/waves_full.json:608（说明）↔ scripts/run/combat.gd:967 | Boss 卡点仍掉 `gate_drop_oil` 灯油 | 灯油 | 掉落本身可达（飘字见 B26）；这里只是指向，不另算误用 | 按 waves_full gate_drop 段改成「回复 + 坍缩值 −1」 |
| C12 | data/synergy.json / scripts/run/skill_link.gd:33–44 | `潮汐守望`、`深海猎人`、`审判庭`（编队羁绊 / 连携名） | 深海猎人、审判庭、潮汐 | 都是原作干员阵营 / 后勤技能名，属于干员原作文本；但「深海猎人」读起来很水月，请用户确认按「不算」处理 | 维持原作名 |

---

## D. 不可达或不算误用（只汇总）

| 类别 | 大致条数 | 说明 |
|---|---|---|
| 干员原作文本 | characters/*.json 约 150 行（lumen 33、skalter 30、skadi 25、gladiia 14、mizuki 13、angelina 6、ulpianus 6、specter 5…），data/lore.json 干员档案约 25 行，ult_text 23/43/108 等 | 引用原作技能 / 档案原文（海嗣、深海猎人、阿戈尔、灯塔），按约定不算 |
| 干员技能 / 特效内部名 | fx_pxplane*.gd、ult_moves*.gd、ult_audio.json、seg_*.gd、ult.gd:2149「灯火」（流明连携演出名） | 原作技能名或内部键，不算 |
| 水月专属 Boss / 敌人脚本 | ishar(_combos)、izumik、bishop、paranoia(_combos)、knight_boss、path、saint、immortal、archon、final_attacks「深海触腕」，约 70 行 | 萨米 Boss 全部用 sami/*.gd，不可达 |
| 灯火低档 / 寂灭分支 | hud_bars.gd:170/174/178/591、hud_v2.gd:210/212/214、hud.gd:542、enemies.gd:589、enemy_ai.gd:141、doctor.gd:436（护灯卡 pool:false）、cards.json:63 | lamp 钉在 50，不会 <30 / ≥70；护灯卡不进池 |
| 溟痕 / 神经 / 灯标 / 鸭爵 / 箱形恐鱼运行时 | hud.gd:521、hud_bars.gd:560/562/587、afflict.gd:47、hud_banners.gd:441「灯标 %dm」/197「鸭爵」、gallery.gd:365/390、run_stats.gd:338、spawner.gd:1334「箱形恐鱼！」 | 萨米没有 mire / beacon / duck / mimic，敌人也没有 nerve 字段 |
| 黑潮的伤害来源名 | run_stats.gd:14/15/162–164（zone / mire / dark / nerve 名） | 萨米圈外伤害 src 是 "cold"，不走 "zone"。**附带发现**：run_stats 的 TAKEN_NAME / ENV_NAME 没有 "cold"，萨米冻死时承伤来源 / 击倒者可能显示原始键或空，建议补「风雪 / 寒冷」 |
| 旧难度表 / 批跑专用 | data.gd:31–41（DIFFICULTY，已无引用）、data.gd:59–69 DIFFICULTY_TIERS「潮位 n · 海面…」（只在 --tide 批跑时显示）、settle_base.gd:230「潮位 %d」、perf_context / perf_report / god_suite / autotest / bot / telemetry / motion_shot（PV 工具）/ enemy_demo / boss_bench / ak_mock（界面样稿） | 玩家进不去 |
| 只预热字形、不显示 | hud.gd:240 横幅预热串、vfx.gd:1029 文字分级判断「黑潮」 | 改 B17 / B18 / B14 时要同步改这两处，否则预热字不对、横幅优先级失效 |
| 水月自己的档案 / 场景数据 | themes/deep_sea/data/lore.json（19 行，键全是水月敌人，和萨米 28 个敌人键零重叠）、enemies.json / waves.json / maps/deep_sea.json | 萨米图鉴取不到 |
| 注释 / 文档键 | balance.json:844/1273、sami mechanics.json:56/1161/1195、sami waves*.json 的 `_doc` / `*_doc`、enemies.json `_script_ph`、waves 的 horde_mix 名「躯壳潮」（只进 telemetry） | 不显示 |
| UI 颜色表遗留键 | ui.gd:28/34 CAT_COL / CAT_EN 的「灯火」「海嗣」 | 藏品 lane_names 已不用这两类 |

---

## 建议实现方式（只写方案）

目标：萨米下不出现水月词，水月局一个像素都不变。

1. **主题文案覆盖表**：每个主题包加 `themes/<id>/data/strings.json`（theme.json 的 data 里登记 `"strings"` 键），内容是「稳定键 → 文本」。例如 `horde.banner`「大 群 来 袭」、`horde.streams`、`threat.up`「威胁上升 · %s —— 新的海嗣浮现」、`zone.name`「黑潮」、`zone.warn`、`zone.out`、`run.open`、`run.clear`、`shop.lines[]`、`squad.affix.shield`、`share.frame`、`medals.set_name`、`diff.presets[i].name/en/desc`、`diff.ocean.*`、`boot.enemy_word`、`title.guide_line`、`loading.tips[]`。水月的 strings.json 原样抄现有文字，萨米写自己的。
2. **公用取文案门面**：在 ThemePack（或 Loc 旁边）加一个 `ThemePack.s(key, fallback)`。先查当前主题的 strings.json，查不到就返回调用处传入的原文 fallback。公用代码把写死的字符串换成 `ThemePack.s("zone.warn", "黑潮将至  %d")`。水月的 strings.json 和 fallback 一字不差，所以水月输出逐字相同。可以拿现有 theme_parity 快检（docs/357：零差异才合）验证，再加一条「水月下 strings 键全命中且和 fallback 相等」的契约测试。英文 / 日文本地化继续走 UI.Loc.s，key 不变，在 Loc 表里按主题分表（l10n_theme_tables 已有先例）。
3. **按机制隐藏，不只是改字**：灯火 / 灯油 / 溟痕 / 灯标 / 神经这些是「萨米没有这套机制」，光改名不够，要按 `g.has_lamp` / `ThemePack.has_mechanic("mire" | "beacon")` 决定显示与否。涉及：hud_bars.draw_top_left 的灯火块、draw_lamp_strip、hud_v2.lamp_item（返回空就跳过）、hud_v3、stats_panel 四处、run_stats「通明时长」、shop 灯油商品、cards.json 灯油 filler（数据加 `"mech": "lamp"`，抽卡时过滤）、combat.gd 灯油掉落、endings 安全的角落「添加燃料」（萨米换选项）、difficulty dmod_lines 的 lamp_hit / oil_drop / mire_dmg / nerve_rate、intro / tour / onboard 的灯火页、gallery 道具与场景条目（场景条目改读主题清单）。水月 has_lamp 为真，这些分支都和原来一样走。
4. **数据表改成主题自有**：萨米 theme.json 的 events_v2 / relics / relic_effects / guide / onboard / medals 换成萨米文件，guide / onboard / lore 继续用 load_merged，共享部分只留中性文字。主题词从共享 game/data/guide.json、onboard.json 移进主题部分：水月主题包加回原句，水月合并结果不变。萨米藏品表做好之前，可以先在萨米 theme.json 加 `relic_exclude`（按 tag：lamp / beacon / nerve / rejection / deep_line），从借来的水月池里剔除。
5. **难度三档进主题**：把 DIFF_PRESETS 的 name / short / en / desc 移到主题（strings.json 或 mechanics.json 的 difficulty 段），D.tier_name() 和 difficulty_screen 先取主题值，取不到再回退 data.gd 原表。水月不写覆盖，走回退，结果不变。
6. **启动页 / 加载页这类早于主题加载的文本**（boot_order「海嗣」、loading_tips、tools/web/loader.js）：启动页能读 build.json theme 的话就分主题出提示，否则改成中性词（「敌人」）。这是唯一会动到水月文字的地方，按「不改水月任何像素」的口径需要用户确认：要么接受中性化，要么启动页按 build.json 主题读两套。
7. **防回归**：快检加一条「萨米词表扫描」：用 `--theme=sami` 跑 touch_layout / card_desc 截图冒烟时，拦截 UI.text / ctext / show_banner / add_text 的输出串，命中水月词表（大群 / 海嗣 / 深海 / 灯火 / 灯油 / 溟痕 / 黑潮 / 潮位 / 潮盾 / 深蓝 / 伊莎玛拉 / 神经损伤 / 排异 / 恐鱼 / 灯标）就报错，白名单放干员原作文本。
