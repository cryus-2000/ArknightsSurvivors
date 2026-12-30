# 像素格合规审计：干员技能 / 水月 Boss / 萨米 Boss 特效（claude/look-unify，只读）

规则：1 美术像素 = 2 屏幕像素（Game.PX = 2），特效须与精灵同格、硬边；不许 AA 软边、半格偏移、非整数缩放 / 旋转贴图、半透明平盘 / 细线细环。

## §1 先看结论：后期着色器 / 低分辨率层到底兜住了什么

1. `optical.gdshader` 的 `pixel_on` / `cell` 分支（第 96–99 行）是**整屏取样**（屏幕 UV 按 cell 格取中心），但 `optical.gd:765` 在低分辨率层开着时把 `pixel_on` 设为 0——**正常情况下这条着色器分支是关的**。
2. 真正把世界层落到 2 px 格上的是 **低分辨率世界层**（`optical.gd:21–35, 412–450, 518–548`）：另开一个共享 World2D 的 SubViewport，`canvas_transform` 缩放 0.5（1 像素 = 2 世界像素 = 1 美术像素），平移取整（`lo_off` 取 floor），最近邻放大铺在 layer −1。整个 `game` 节点子树（wcv / foe_top / fx_add / squad.cv / grains）都画进去；只有 CanvasLayer（发光层 layer 1、界面层 10）不进。发光层 `_draw_glow` 已手工 `floor(/2)*2` 取整，合规。
3. 开启条件：`optical.wanted()` = `render/optical`（缺省 1）且画质 ≠「低」，再加 `render/optical_lowres`（缺省 1）。`auto_mask` 在代码里从没被置位，所以中 / 高档（桌面、网页、手机缺省「中」）**始终开着**；**画质「低」（软件渲染、`mobile_low` 旋钮）和无头时整套关掉，世界层按屏幕分辨率画，什么都不落格**。
4. 因此在中 / 高档：
   - 类 1（AA）：范围内**没有一处** `antialiased = true`（唯一命中 `fx_pxplane_tx.gd:404` 的 `true` 是「贴地」参数，不是 AA）。`draw_circle / draw_colored_polygon / TriBatch` 都是无 AA 三角形，进低分辨率层后是硬边像素。剩下的问题只是「几何形太规整、不像像素画」（低段数多边形圆的直边、大面积纯几何刀光），属于观感，不是格子问题。
   - 类 2（未取整坐标）：光栅化已经在美术像素格上，**不会出半格**；残余问题是小数坐标逐帧四舍五入不同造成的 1 格抖动 / 边缘爬行。另：`lo_vp` 没设 `snap_2d_transforms_to_pixel / snap_2d_vertices_to_pixel`（project.godot 33–34 行的这两项只作用于根视口），SubViewport 缺省是关的。
   - 类 3（旋转 / 非整数缩放贴图）：**没兜住**。最近邻在低分辨率格上重采样，结果仍在格上，但贴图像素被旋转成锯齿、非整数缩放出现「有的格子双倍、有的被吞」（mixel），转动时整片爬行——这是目前最显眼的违规。
   - 类 4（细线 w < 2 世界像素 = 不到 1 美术像素）：低分辨率层里线宽不足 1 像素，**会断线 / 闪烁**（光栅化按像素中心取舍）；w = −1 的发丝线反而是 1 美术像素实线（合规，范围内 0 处）。
   - 类 5（半透明平盘）：与格子无关，着色器不处理，**照旧违规**。
5. 画质「低」：类 1、2、4 全部恢复成真问题（1 屏幕像素细线、半格偏移、多边形圆按屏幕分辨率出平滑边）。

## §2 已有、可直接借道的落格助手

| 助手 | 位置 | 做了什么 | 现状 |
|---|---|---|---|
| 低分辨率世界层 | `render/optical.gd` `_set_lo` / `_lo_step` | 整个世界画布按 2 px 格栅格化 | 中 / 高档常开；低档关 |
| `vfx.int_scale(s)` | `render/vfx.gd:1646` | 贴图缩放取到整数个美术像素（低分辨率层开时） | 直接调用只有 5 处：ob_fx.gd:231、late_read.gd:70/78（即 LateRead.grow_scale，后期放大路径都经它）、world.gd:634、world_fx_draw.gd:463 |
| `FD.dst / FD.blit` | `render/frame_dst.gd:15/30` | 落点 `round()`——**只取到 1 世界像素，不是 2**；不处理旋转 | vfx.spr / spr_on / EnemyAtlas 都走它 |
| `fx_pxplane._draw_strip` | `render/fx_pxplane.gd:1220` | 1 纹素 = PX、不旋转、只镜像——合规画法 | 转平面各干员主用 |
| `fx_pxplane._snap / fx_recipe._snap / boss_attack_draw._snap / mech_fx._snap / ult_px_exusiai._snap / magma_projectile._snap / ulpianus_impact._snap` | 各文件 | 坐标取到 2 px 格 | 各自私有，七份重复 |
| `ult_draw._span / _px_poly / _px_disc / _px_frag / _px_thick` | `run/ult_draw.gd:111–182` | 扫描线把多边形 / 圆盘 / 粗线拆成 G×G 格对齐的方块 | 只在终结技冲击帧 / 剪影用；可抽成公共件 |
| 发光层取整 | `optical.gd` `_draw_trails` | `floor(/2)*2` + 2×2 方块 | 合规 |
| TriBatch（`world.tb_*`） | `render/tri_batch.gd` | 无 AA 三角形合批；**不取整、不夹最小线宽** | `tb_line` 缺省 w = 1.0（半个美术像素） |

`fx_pxplane._draw_raw`（1300）与 `_tx_draw_raw_lines`（1555）只在 `fx/px_plane = 2`（旧做法对照，12-30 连代码一起删了）时走，`data/balance.json:1114` 缺省 1，**不计入现网问题**。萨米 Boss 各脚本 `draw()` 里 `if fxm != null: …; return` 之后的画法都是「没有 fx 机制时的占位」，正常对局不画（例外：`vine.gd:582` 食草花占位圆，正常对局也画）。

## §3 最严重的 15 处（按后期画面出现量 × 面积排）

| # | 归属 | 位置 | 类 | 说明 |
|---|---|---|---|---|
| 1 | 全体干员子弹 | `render/world.gd:1704, 1706` → `vfx.spr_rot`（vfx.gd:1050） | 3 | 每发子弹按速度角任意旋转（缩放：放大路径 1704 经 grow_scale 已取整，1706 的 `Game.PX * vk` 未取整；同函数 1697 火弹另有 α 0.2 光晕盘）；后期同屏上百发 |
| 2 | 近战刀光 `slash` | `render/world_fx_draw.gd:590` | 3 | `draw_set_transform(f.pos, f.ang)` 后画帧条，任意角旋转；所有近战干员每次出手 |
| 3 | 干员帧条公共件 `fx_frame` | `characters/blocks/ob_fx.gd:255`（约 22 处调用：斯卡蒂浪、塞雷娅、逻各斯、水月、归溟、苏苏洛…） | 3 | 任意角 + `sc*stretch/h`，按半径拟合（fit）的不过 int_scale |
| 4 | 干员技能帧条 `_fx_strip` / `draw_spr_rot` | `characters/character.gd:2885`；`characters/op_api.gd:511–520`（维什戴尔 4、铃兰 3、艾雅法拉 5、逻各斯 5、流明、乌尔比安…） | 3 | 同上，旋转 + 小数缩放（如 `g.PX * 1.9`、`r*1.7/fw`、`13/24`） |
| 5 | 后期剑气 / 成长弹 | `characters/blocks/vis_growth.gd:511, 537`（qi_scale 1.4）、`:588–637` 细线 | 3 / 4 | 后期才出现、数量大 |
| 6 | 水月 Boss 弹幕地面光 | `render/boss_bullet_draw.gd:526–528` | 5 | 每颗 Boss 弹脚下 3 张半透明椭圆（α 0.35 / 0.07 / 0.10），最终 Boss 弹幕同屏数百 |
| 7 | 敌弹光晕 + 弹体 | `render/world_ebullet_draw.gd:176–186`（光晕 α 0.25–0.3）、`199/202`（spr_rot 旋转）、`239/250/253`（环 w 1.5） | 3 / 4 / 5 | 所有敌弹（含 Boss 子弹）；`_draw_eb_old` 47–122 同款 |
| 8 | 水月 Boss 光束 | `render/boss_beam.gd:89, 106` | 3 | 光束贴图按 (b−a) 角旋转、k = 2/3 缩放平铺；另有 `_paranoia_* / _web_* / _izumik_*` 1–1.5 宽细线 11 处 |
| 9 | 艾雅法拉火球 | `render/fx_pxplane.gd:1425 _ey_strip_rot`（经 fx_pxplane_ey.gd:476） | 3 | 5 个 45° 烘焙方向后再转余量 ≤22.5°；后期火雨满屏 |
| 10 | 维什戴尔 / 艾雅法拉 光晕盘 | `seg_wisadel.gd:1015–1060, 1141–1247`（18 处）、`seg_eyjafjalla.gd:647–796`（15 处）、`magma_projectile.gd:16–22, 97` | 5 | `draw_circle` 半透明大盘（爆点 / 闪光 / 烟 / 熔岩光晕），直接 `draw_circle` 不合批 |
| 11 | 萨米特效帧条 `draw_front` | `themes/sami/mech/mech_fx.gd:518`（`play()` 调用 230/233/626：k = 1.8 / 1.7 → 实际缩放 3.6 / 3.4） | 3 | 所有萨米敌人命中 / 施法帧条：旋转 + 非整数缩放 |
| 12 | 萨米利刃大斩 | `mech_fx.gd:6225, 6229 _big_slash2`；同函数 `_glow_px_tex` 半透明辉光块 | 3 / 5 | 大面积红黑刀光旋转 + scl 缩放 |
| 13 | 萨米雾带 | `mech_fx.gd:977 _band`、`2033 _band_tex`（25 处调用） | 3 / 5 | 128×32 贴图沿任意角铺开、纵向按 hw×2.6/32 非整数拉伸、上下柔边 |
| 14 | 萨米大闪 / 坑 / 刃影 | `mech_fx.gd:4020 _draw_white_flash`（tb_circle α 0.85k）、`1258–1260 _blade_ground`、`3826`、`6958 _collapse_hole` | 5 | 大面积半透明圆 |
| 15 | 水月 Boss 预警 | `render/world_tells_draw.gd:235`（预警贴图旋转 + half×2/16 缩放）、`257`（预警圆填充 α 0.18–0.28）、`222/248`（1–1.5 宽描边）；`paranoia_combo_draw.gd` 15 处 1–1.5 细线、`:296` 900 px 半透明地面盘 | 3 / 4 / 5 | Boss 战全程在画 |

另需留意：`run/ult_draw.gd:39–42`（终结技起手干员立绘按 `lerp(1, 1.25)` 小数放大，每次终结技都出现 mixel）、`ult_draw.gd:307–310`、`ult_px_exusiai.gd:255`（k2 = 2.4）、`seg_logos.gd:699/742/788`、`seg_texas.gd:518/803/808`、`seg_siege.gd:542`。

## §4 各类总数（扫描器口径，见 §6 说明）

| 组 | 1 圆 | 1 多边形 | 3 | 4 细(w<2) | 4 发丝(w=-1) | 5 盘 |
|---|---|---|---|---|---|---|
| (a) 干员技能 / 终结技 / 连携 | 193 | 82 | 39 | 83 | 0 | 134 |
| (b) 水月 Boss（deep_sea） | 19 | 27 | 10 | 40 | 0 | 27 |
| (c) 萨米 Boss 与 sami 特效 | 52 | 31 | 10 | 6 | 0 | 28 |

类 2（未取整坐标）：绘制调用首两参数里没有 round/floor/snap 的，(a) 910/1048、(b) 258/270、(c) 400/556 —— 几乎全部，单列意义不大，见 §1 结论。

另：`vfx.spr_rot` / `op.draw_spr_rot` 的旋转贴图调用点（扫描器的 draw_set_transform 规则抓不到，手工计）：(a) 约 33 处（world.gd 3、world_fx_draw.gd 7、seg_eyjafjalla 5、seg_logos 5、magma_projectile 3、seg_suzuran 2、seg_ulpianus 2、vis_growth 2、exusiai / lumen / wisadel / data_operator 各 1）；(b) 7 处（world_ebullet_draw 5、final_boss_materials 2）。其中 ang 恒为 0、只有小数缩放的约 10 处（如 eyjafjalla:714 `l.r*1.3/62`、magma_projectile:104/174、world_fx_draw:227/312）。

## §5 建议的系统性修法（按性价比）

1. **最便宜、零 GDScript 开销**：`optical.gd` 建 `lo_vp` 时补 `lo_vp.snap_2d_transforms_to_pixel = true` 与 `lo_vp.snap_2d_vertices_to_pixel = true`（根视口已经开了；按 Godot 4 文档 SubViewport 这两项缺省为关，代码里也没设——未实测确认）。GPU 侧把所有顶点 / 变换吸到低分辨率像素（= 美术像素）上，类 2 的逐帧抖动、多边形圆边缘爬行一次清掉；不影响合批、不增加调用。需要同种子对照看一眼（旋转贴图在吸附后可能多一点跳格）。
2. **低画质也落格**：把低分辨率层从「光学观感」里拆出来，画质「低」时也开（低档只关光学着色器、发光层、GPU 粒子）。低分辨率层本身是 1/4 像素量的渲染目标（720p 下约 640×360×4 B ≈ 0.9 MB），世界层填充率反而降到 1/4；代价是多一次全屏最近邻贴图和一份渲染目标内存——手机「不崩优先」要在 iPhone 上量一次峰值。
3. **类 3 收口到两个函数**：`vfx.spr_rot`（vfx.gd:1050）与 `ob_fx.fx_frame`（ob_fx.gd:247）里统一 ① 缩放过 `int_scale`（已有，开销是每帧一次缓存判断）；② 角度量化到帧条已烘焙的方向 + 镜像（像 `_ey_strip_rot` 的 5 向桶，但不再补余量），没有多向帧条的按 90° 吸附。再把 `world_fx_draw.gd:590`、`character.gd:2885`、`boss_beam.gd:89/106`、`mech_fx.gd:518/977/2033/6225` 这几处手写 `draw_set_transform` 改走同一助手。开销：比现在更省（少一次变换矩阵）；画面代价是子弹 / 刀光朝向变粗，要按招式挑哪些必须补烘焙方向帧（烘焙 8/16 向会按方向数倍增贴图内存，网页包体 / 内存要算）。
4. **类 4 在 TriBatch 里夹最小线宽**：`tri_batch.gd` 的 `line_q / ring_n / arc_q / strip_tris` 里 `w = maxf(w, 2.0)`（`tb_line` 缺省值同时改 2.0），每调用一次 `maxf`，开销可忽略；类 4 共 a 83 / b 40 / c 6 处（含 tb_ 调用），其中直接 `draw_line / draw_arc / draw_polyline` 的 1–1.5 宽只能逐处改或换成 `tb_line`（换成合批还顺带省绘制调用）。
5. **类 5 无法靠取整解决**：半透明平盘要么改实心小核 + 像素块光点（照 `ult_draw._px_frag` 的碎块做法），要么给特效画布挂一个「α 按 2×2 Bayer 抖动二值化」的 CanvasItem 材质（只挂在专门的特效画布上，别挂世界画布，否则精灵淡入淡出也被抖动）；着色器开销很小，但需要把这些盘从 wcv 挪到独立画布，涉及排序。建议先改 §3 的 #6、#7、#10、#14 这几处大面积 / 高频的。
6. 不建议在 `tb_*` 里逐顶点取整：低分辨率层下几乎没有收益（光栅已在格上），却给每帧几千个顶点加 GDScript 运算（网页帧时瓶颈正是 GDScript，docs/50）。若要做，只吸圆心 / 端点（每调用 1–2 次 round），或直接用第 1 条的视口吸附代替。

## §6 方法与口径

- 扫描器（scratchpad/scan.py）逐行抓 `draw_circle/arc/line/polyline/multiline/polygon/colored_polygon/rect/set_transform(_matrix)` 与 `tb_*`，按参数判：AA = 末参 `true`；4 细 = 宽度字面量 0 < w < 2（`tb_line` 缺宽 = 1.0 也算）；3 = `draw_set_transform` 角度非 0 或缩放不是 ±1/±2，且其后 6 行内有贴图绘制；5 = 实心圆、颜色 α 字面量 < 0.85 或含淡出乘子、半径 ≥ 6 或为变量；1 圆 = 所有实心 `draw_circle`（无 AA，计数只供参考）；1 多边形 = `draw_colored_polygon / draw_polygon`。
- 宽度 / 半径是变量时不判细线，所以类 4 是下限；半透明判断靠启发式，可能有少量误报（如刻意的暗色接地影）。
- 范围：(a) characters/**、run/ult_*.gd、render/fx_*.gd、world_fx_draw.gd、world_aura_draw.gd；(b) enemies/bosses/*.gd、boss_attack_draw / boss_beam / boss_bullet_draw / izumik_attack_draw / ishar_tell_draw / paranoia_combo_draw / final_attack_grains / laser_draw / break_ring / ground_crack / world_tells_draw / world_ebullet_draw、enemies/final_attacks.gd；(c) enemies/bosses/sami/*.gd、themes/sami/mech/*.gd。world_aura_draw / world_tells_draw / world_ebullet_draw 里也混有灯标、普通怪的内容，按 match 分支名标出。
- `boss_attack_draw.gd`、`izumik_attack_draw.gd`、`ult_px_*`（除 exusiai:255）、`fx_pxplane_*` 的转平面主路径、`mech_fx` 的颗粒（`_snap` + 2×2 方块）基本合规，表里只剩零星项。

## §7 按归属分组的明细

### (a) 干员技能 / 终结技 / 连携

| 归属 | 1圆 | 1多边形 | 3 | 4细 | 4发丝 | 5盘 | 3/4细/5 的位置（file:line） |
|---|---|---|---|---|---|---|---|
| wisadel | 26 | 7 | 0 | 3 | 0 | 18 | 4thin: seg_wisadel.gd:1046, seg_wisadel.gd:1094, seg_wisadel.gd:1243<br>5disc: seg_wisadel.gd:1015, seg_wisadel.gd:1036, seg_wisadel.gd:1038, seg_wisadel.gd:1039, seg_wisadel.gd:1040, seg_wisadel.gd:1049, seg_wisadel.gd:1050, seg_wisadel.gd:1058, seg_wisadel.gd:1059, seg_wisadel.gd:1060, seg_wisadel.gd:1077, seg_wisadel.gd:1141, seg_wisadel.gd:1157, seg_wisadel.gd:1188, seg_wisadel.gd:1206, seg_wisadel.gd:1242, seg_wisadel.gd:1246, seg_wisadel.gd:1247 |
| eyjafjalla | 22 | 4 | 0 | 0 | 0 | 15 | 5disc: seg_eyjafjalla.gd:647, seg_eyjafjalla.gd:650, seg_eyjafjalla.gd:652, seg_eyjafjalla.gd:667, seg_eyjafjalla.gd:680, seg_eyjafjalla.gd:682, seg_eyjafjalla.gd:687, seg_eyjafjalla.gd:709, seg_eyjafjalla.gd:710, seg_eyjafjalla.gd:723, seg_eyjafjalla.gd:785, seg_eyjafjalla.gd:786, seg_eyjafjalla.gd:796, seg_eyjafjalla.gd:1059, seg_eyjafjalla.gd:1071 |
| logos | 9 | 2 | 3 | 8 | 0 | 6 | 3: seg_logos.gd:699, seg_logos.gd:742, seg_logos.gd:788<br>4thin: seg_logos.gd:526, seg_logos.gd:542, seg_logos.gd:548, seg_logos.gd:825, seg_logos.gd:826, seg_logos.gd:827, seg_logos.gd:1106, seg_logos.gd:1116<br>5disc: seg_logos.gd:540, seg_logos.gd:547, seg_logos.gd:796, seg_logos.gd:806, seg_logos.gd:811, seg_logos.gd:831 |
| suzuran | 12 | 3 | 0 | 3 | 0 | 7 | 4thin: seg_suzuran.gd:735, seg_suzuran.gd:738, seg_suzuran.gd:761<br>5disc: seg_suzuran.gd:624, seg_suzuran.gd:689, seg_suzuran.gd:696, seg_suzuran.gd:702, seg_suzuran.gd:706, seg_suzuran.gd:707, seg_suzuran.gd:717 |
| lumen | 8 | 3 | 0 | 4 | 0 | 7 | 4thin: seg_lumen.gd:568, seg_lumen.gd:593, seg_lumen.gd:603, seg_lumen.gd:606<br>5disc: seg_lumen.gd:536, seg_lumen.gd:558, seg_lumen.gd:620, seg_lumen.gd:621, seg_lumen.gd:625, seg_lumen.gd:632, seg_lumen.gd:780 |
| saria | 4 | 5 | 0 | 10 | 0 | 1 | 4thin: seg_saria.gd:441, seg_saria.gd:928, seg_saria.gd:929, seg_saria.gd:936, seg_saria.gd:937, seg_saria.gd:978, seg_saria.gd:979, seg_saria.gd:1010, seg_saria.gd:1014, seg_saria.gd:1024<br>5disc: seg_saria.gd:925 |
| specter | 9 | 4 | 0 | 3 | 0 | 4 | 4thin: seg_specter.gd:605, seg_specter.gd:606, seg_specter.gd:687<br>5disc: seg_specter.gd:604, seg_specter.gd:623, seg_specter.gd:820, seg_specter.gd:826 |
| mizuki | 3 | 0 | 1 | 5 | 0 | 3 | 3: seg_mizuki.gd:463<br>4thin: seg_mizuki.gd:448, seg_mizuki.gd:455, seg_mizuki.gd:495, seg_mizuki.gd:502, seg_mizuki.gd:700<br>5disc: seg_mizuki.gd:465, seg_mizuki.gd:490, seg_mizuki.gd:494 |
| wisadel（转平面 fx_pxplane_wd） | 6 | 0 | 0 | 0 | 0 | 6 | 5disc: fx_pxplane_wd.gd:175, fx_pxplane_wd.gd:192, fx_pxplane_wd.gd:193, fx_pxplane_wd.gd:220, fx_pxplane_wd.gd:221, fx_pxplane_wd.gd:238 |
| ulpianus | 5 | 1 | 0 | 6 | 0 | 0 | 4thin: seg_ulpianus.gd:780, seg_ulpianus.gd:907, seg_ulpianus.gd:947, seg_ulpianus.gd:952, seg_ulpianus.gd:982, seg_ulpianus.gd:997 |
| world_aura_draw · draw_beacons | 7 | 1 | 0 | 1 | 0 | 4 | 4thin: world_aura_draw.gd:233<br>5disc: world_aura_draw.gd:224, world_aura_draw.gd:244, world_aura_draw.gd:266, world_aura_draw.gd:273 |
| siege | 5 | 4 | 1 | 0 | 0 | 4 | 3: seg_siege.gd:542<br>5disc: seg_siege.gd:629, seg_siege.gd:630, seg_siege.gd:638, seg_siege.gd:679 |
| ob_summon · sm_draw | 4 | 0 | 1 | 0 | 0 | 4 | 3: ob_summon.gd:753<br>5disc: ob_summon.gd:760, ob_summon.gd:761, ob_summon.gd:762, ob_summon.gd:764 |
| texas | 2 | 0 | 3 | 0 | 0 | 2 | 3: seg_texas.gd:518, seg_texas.gd:803, seg_texas.gd:808<br>5disc: seg_texas.gd:772, seg_texas.gd:773 |
| world_aura_draw · _burden_ring | 0 | 0 | 0 | 6 | 0 | 1 | 4thin: world_aura_draw.gd:136, world_aura_draw.gd:139, world_aura_draw.gd:148, world_aura_draw.gd:151, world_aura_draw.gd:153, world_aura_draw.gd:155<br>5disc: world_aura_draw.gd:132 |
| data_operator · _draw_fields | 5 | 0 | 0 | 2 | 0 | 2 | 4thin: data_operator.gd:1855, data_operator.gd:1876<br>5disc: data_operator.gd:1853, data_operator.gd:1871 |
| character · draw_pfx | 4 | 3 | 0 | 0 | 0 | 4 | 5disc: character.gd:700, character.gd:702, character.gd:703, character.gd:721 |
| eyjafjalla（magma_projectile） | 4 | 2 | 0 | 0 | 0 | 4 | 5disc: magma_projectile.gd:16, magma_projectile.gd:21, magma_projectile.gd:22, magma_projectile.gd:97 |
| exusiai | 2 | 1 | 0 | 3 | 0 | 1 | 4thin: seg_exusiai.gd:920, seg_exusiai.gd:939, seg_exusiai.gd:965<br>5disc: seg_exusiai.gd:638 |
| ob_summon · mf_draw_pfx | 3 | 4 | 0 | 0 | 0 | 3 | 5disc: ob_summon.gd:2289, ob_summon.gd:2290, ob_summon.gd:2307 |
| squad · draw_leader_mark | 4 | 0 | 0 | 1 | 0 | 2 | 4thin: squad.gd:1453<br>5disc: squad.gd:1444, squad.gd:1445 |
| world_aura_draw · draw_nest_auras | 0 | 0 | 0 | 2 | 0 | 3 | 4thin: world_aura_draw.gd:58, world_aura_draw.gd:93<br>5disc: world_aura_draw.gd:69, world_aura_draw.gd:84, world_aura_draw.gd:90 |
| vis_growth · _qi_saw | 3 | 1 | 0 | 2 | 0 | 1 | 4thin: vis_growth.gd:633, vis_growth.gd:637<br>5disc: vis_growth.gd:622 |
| world_aura_draw · _izu_lamps | 3 | 0 | 0 | 1 | 0 | 2 | 4thin: world_aura_draw.gd:176<br>5disc: world_aura_draw.gd:184, world_aura_draw.gd:196 |
| fx_pxplane | 0 | 0 | 3 | 0 | 0 | 0 | 3: fx_pxplane.gd:1300, fx_pxplane.gd:1425, fx_pxplane.gd:1555 |
| fx_recipe | 1 | 17 | 0 | 0 | 0 | 1 | 5disc: fx_recipe.gd:870 |
| ob_hw · _h3ir_draw_over | 2 | 0 | 0 | 1 | 0 | 2 | 4thin: ob_hw.gd:704<br>5disc: ob_hw.gd:693, ob_hw.gd:694 |
| ob_summon · _mark_draw | 2 | 0 | 0 | 1 | 0 | 2 | 4thin: ob_summon.gd:877<br>5disc: ob_summon.gd:911, ob_summon.gd:920 |
| batch_canvas | 1 | 1 | 2 | 0 | 0 | 0 | 3: batch_canvas.gd:132, batch_canvas.gd:154 |
| data_operator · _draw_shots | 2 | 0 | 0 | 1 | 0 | 1 | 4thin: data_operator.gd:1914<br>5disc: data_operator.gd:1907 |
| world_fx_draw · marc | 0 | 0 | 0 | 3 | 0 | 0 | 4thin: world_fx_draw.gd:206, world_fx_draw.gd:208, world_fx_draw.gd:209 |
| world_fx_draw · explode | 2 | 0 | 0 | 0 | 0 | 2 | 5disc: world_fx_draw.gd:302, world_fx_draw.gd:303 |
| world_fx_draw · tide_trail | 2 | 0 | 0 | 0 | 0 | 2 | 5disc: world_fx_draw.gd:360, world_fx_draw.gd:365 |
| ult_draw · _draw_stage | 0 | 0 | 2 | 0 | 0 | 0 | 3: ult_draw.gd:39, ult_draw.gd:41 |
| ult_draw · _draw_sf | 0 | 0 | 2 | 0 | 0 | 0 | 3: ult_draw.gd:307, ult_draw.gd:309 |
| skalter | 1 | 0 | 0 | 1 | 0 | 1 | 4thin: seg_skalter.gd:447<br>5disc: seg_skalter.gd:210 |
| world_fx_draw · lob_shell | 3 | 0 | 0 | 0 | 0 | 1 | 5disc: world_fx_draw.gd:378 |
| vis_growth · _qi_thrust | 0 | 2 | 0 | 2 | 0 | 0 | 4thin: vis_growth.gd:588, vis_growth.gd:590 |
| ob_elite | 2 | 1 | 0 | 0 | 0 | 1 | 5disc: ob_elite.gd:506 |
| ob_summon · sm_draw_over | 0 | 0 | 0 | 2 | 0 | 0 | 4thin: ob_summon.gd:968, ob_summon.gd:969 |
| angelina | 0 | 0 | 0 | 2 | 0 | 0 | 4thin: seg_angelina.gd:186, seg_angelina.gd:189 |
| vis_growth · draw | 2 | 0 | 0 | 0 | 0 | 1 | 5disc: vis_growth.gd:488 |
| vis_growth · _qi_tentacle | 2 | 0 | 0 | 0 | 0 | 1 | 5disc: vis_growth.gd:655 |
| world_fx_draw · mire_recoil | 0 | 0 | 0 | 1 | 0 | 1 | 4thin: world_fx_draw.gd:287<br>5disc: world_fx_draw.gd:285 |
| world_fx_draw · drain | 2 | 0 | 0 | 0 | 0 | 1 | 5disc: world_fx_draw.gd:329 |
| skadi | 1 | 1 | 0 | 0 | 0 | 1 | 5disc: seg_skadi.gd:283 |
| m3_hp | 0 | 0 | 1 | 0 | 0 | 0 | 3: m3_hp.gd:318 |
| ob_fx | 0 | 0 | 1 | 0 | 0 | 0 | 3: ob_fx.gd:255 |
| ob_summon · sm_shadows | 1 | 0 | 0 | 0 | 0 | 1 | 5disc: ob_summon.gd:707 |
| character · _draw_downed | 0 | 0 | 1 | 0 | 0 | 0 | 3: character.gd:2793 |
| character · _strip | 0 | 0 | 1 | 0 | 0 | 0 | 3: character.gd:2858 |
| character · _fx_strip | 0 | 0 | 1 | 0 | 0 | 0 | 3: character.gd:2885 |
| data_operator · draw_entities_floor | 1 | 0 | 0 | 0 | 0 | 1 | 5disc: data_operator.gd:1754 |
| world_fx_draw · frost | 1 | 0 | 0 | 0 | 0 | 1 | 5disc: world_fx_draw.gd:91 |
| world_fx_draw · blood | 1 | 0 | 0 | 0 | 0 | 1 | 5disc: world_fx_draw.gd:296 |
| world_fx_draw · beacon_burst | 1 | 0 | 0 | 0 | 0 | 1 | 5disc: world_fx_draw.gd:334 |
| world_fx_draw · glint | 1 | 0 | 0 | 0 | 0 | 1 | 5disc: world_fx_draw.gd:372 |
| world_fx_draw · rift | 1 | 0 | 0 | 0 | 0 | 1 | 5disc: world_fx_draw.gd:423 |
| world_fx_draw · impact | 1 | 0 | 0 | 0 | 0 | 1 | 5disc: world_fx_draw.gd:475 |
| world_fx_draw · burst | 1 | 0 | 0 | 0 | 0 | 1 | 5disc: world_fx_draw.gd:481 |
| world_fx_draw · boss_down | 1 | 0 | 0 | 0 | 0 | 1 | 5disc: world_fx_draw.gd:562 |
| world_fx_draw · slash | 0 | 0 | 1 | 0 | 0 | 0 | 3: world_fx_draw.gd:590 |
| skadi（转平面 fx_pxplane_sk） | 1 | 0 | 0 | 0 | 0 | 1 | 5disc: fx_pxplane_sk.gd:1005 |
| ult_draw · _draw_lf | 0 | 0 | 1 | 0 | 0 | 0 | 3: ult_draw.gd:365 |
| ult_px_exusiai | 0 | 0 | 1 | 0 | 0 | 0 | 3: ult_px_exusiai.gd:255 |
| ob_summon · mf_draw_guards | 0 | 1 | 0 | 1 | 0 | 0 | 4thin: ob_summon.gd:1573 |
| op_api | 0 | 1 | 0 | 1 | 0 | 0 | 4thin: op_api.gd:536 |
| ob_hw · _h3_draw_thrust | 0 | 0 | 0 | 1 | 0 | 0 | 4thin: ob_hw.gd:759 |
| ob_hw · _h4e_draw_floor | 0 | 0 | 0 | 1 | 0 | 0 | 4thin: ob_hw.gd:1402 |
| world_aura_draw · _scream_aura | 0 | 0 | 0 | 0 | 0 | 1 | 5disc: world_aura_draw.gd:114 |
| world_fx_draw · frost_track | 0 | 0 | 0 | 1 | 0 | 0 | 4thin: world_fx_draw.gd:106 |
| world_fx_draw · tendril | 0 | 0 | 0 | 1 | 0 | 0 | 4thin: world_fx_draw.gd:437 |
| world_fx_draw · sprite | 0 | 0 | 0 | 1 | 0 | 0 | 4thin: world_fx_draw.gd:465 |
| world_fx_draw · quake | 0 | 0 | 0 | 1 | 0 | 0 | 4thin: world_fx_draw.gd:512 |
| eyjafjalla（转平面 fx_pxplane_ey） | 0 | 0 | 0 | 1 | 0 | 0 | 4thin: fx_pxplane_ey.gd:499 |
| vis_growth · _qi_blunt | 0 | 4 | 0 | 0 | 0 | 0 | — |
| ob_core | 1 | 0 | 0 | 0 | 0 | 0 | — |
| ob_hw · _h4e_draw_over | 1 | 0 | 0 | 0 | 0 | 0 | — |
| ob_summon · mf_draw | 1 | 0 | 0 | 0 | 0 | 0 | — |
| gladiia | 1 | 0 | 0 | 0 | 0 | 0 | — |
| character · draw_body | 1 | 0 | 0 | 0 | 0 | 0 | — |
| world_fx_draw · spear_fly | 1 | 0 | 0 | 0 | 0 | 0 | — |
| world_fx_draw · tide_link | 1 | 0 | 0 | 0 | 0 | 0 | — |
| ob_hw · _h4e_draw_pfx | 0 | 2 | 0 | 0 | 0 | 0 | — |
| vis_growth · _qi_blade | 0 | 2 | 0 | 0 | 0 | 0 | — |
| ob_hw · _h3_quad | 0 | 1 | 0 | 0 | 0 | 0 | — |
| hoshiguma | 0 | 1 | 0 | 0 | 0 | 0 | — |
| world_fx_draw · shard | 0 | 1 | 0 | 0 | 0 | 0 | — |
| world_fx_draw · _crescent | 0 | 1 | 0 | 0 | 0 | 0 | — |
| logos（转平面 fx_pxplane_lg） | 0 | 1 | 0 | 0 | 0 | 0 | — |

### (b) 水月 Boss（deep_sea）

| 归属 | 1圆 | 1多边形 | 3 | 4细 | 4发丝 | 5盘 | 3/4细/5 的位置（file:line） |
|---|---|---|---|---|---|---|---|
| world_ebullet_draw · nerve | 0 | 0 | 0 | 6 | 0 | 4 | 4thin: world_ebullet_draw.gd:108, world_ebullet_draw.gd:119, world_ebullet_draw.gd:122, world_ebullet_draw.gd:239, world_ebullet_draw.gd:250, world_ebullet_draw.gd:253<br>5disc: world_ebullet_draw.gd:55, world_ebullet_draw.gd:57, world_ebullet_draw.gd:184, world_ebullet_draw.gd:186 |
| paranoia_combo_draw · draw_top | 2 | 2 | 0 | 5 | 0 | 2 | 4thin: paranoia_combo_draw.gd:20, paranoia_combo_draw.gd:76, paranoia_combo_draw.gd:129, paranoia_combo_draw.gd:130, paranoia_combo_draw.gd:150<br>5disc: paranoia_combo_draw.gd:19, paranoia_combo_draw.gd:60 |
| ishar_tell_draw | 3 | 12 | 0 | 0 | 0 | 3 | 5disc: ishar_tell_draw.gd:119, ishar_tell_draw.gd:121, ishar_tell_draw.gd:122 |
| world_tells_draw · _tell_line | 0 | 1 | 2 | 2 | 0 | 0 | 3: world_tells_draw.gd:235, world_tells_draw.gd:242<br>4thin: world_tells_draw.gd:222, world_tells_draw.gd:248 |
| world_tells_draw · _draw_stakes | 1 | 1 | 0 | 3 | 0 | 1 | 4thin: world_tells_draw.gd:320, world_tells_draw.gd:338, world_tells_draw.gd:342<br>5disc: world_tells_draw.gd:319 |
| world_ebullet_draw · _draw_tail | 4 | 0 | 1 | 0 | 0 | 1 | 3: world_ebullet_draw.gd:293<br>5disc: world_ebullet_draw.gd:279 |
| world_tells_draw · _boss_state | 1 | 0 | 0 | 2 | 0 | 1 | 4thin: world_tells_draw.gd:147, world_tells_draw.gd:152<br>5disc: world_tells_draw.gd:144 |
| paranoia_combo_draw · _howl_warn | 0 | 1 | 0 | 3 | 0 | 0 | 4thin: paranoia_combo_draw.gd:351, paranoia_combo_draw.gd:353, paranoia_combo_draw.gd:356 |
| boss_bullet_draw | 0 | 0 | 0 | 0 | 0 | 3 | 5disc: boss_bullet_draw.gd:526, boss_bullet_draw.gd:527, boss_bullet_draw.gd:528 |
| world_tells_draw · _tell_circle | 1 | 0 | 1 | 0 | 0 | 1 | 3: world_tells_draw.gd:262<br>5disc: world_tells_draw.gd:257 |
| boss_beam · _izumik_top | 1 | 1 | 0 | 2 | 0 | 0 | 4thin: boss_beam.gd:292, boss_beam.gd:297 |
| paranoia_combo_draw · draw_ground | 1 | 1 | 0 | 1 | 0 | 1 | 4thin: paranoia_combo_draw.gd:327<br>5disc: paranoia_combo_draw.gd:296 |
| boss_beam · _web_top | 1 | 0 | 0 | 2 | 0 | 0 | 4thin: boss_beam.gd:246, boss_beam.gd:247 |
| world_tells_draw · _cocoon_fx | 1 | 0 | 0 | 1 | 0 | 1 | 4thin: world_tells_draw.gd:205<br>5disc: world_tells_draw.gd:190 |
| paranoia_combo_draw · _tide_stain | 0 | 2 | 0 | 2 | 0 | 0 | 4thin: paranoia_combo_draw.gd:257, paranoia_combo_draw.gd:261 |
| boss_beam · draw_ground | 0 | 0 | 0 | 2 | 0 | 0 | 4thin: boss_beam.gd:522, boss_beam.gd:523 |
| world_ebullet_draw · _draw_eb_old | 0 | 0 | 0 | 0 | 0 | 2 | 5disc: world_ebullet_draw.gd:39, world_ebullet_draw.gd:47 |
| world_ebullet_draw · acid | 0 | 0 | 0 | 0 | 0 | 2 | 5disc: world_ebullet_draw.gd:51, world_ebullet_draw.gd:180 |
| world_ebullet_draw · nova | 0 | 0 | 0 | 0 | 0 | 2 | 5disc: world_ebullet_draw.gd:53, world_ebullet_draw.gd:182 |
| world_ebullet_draw · _draw_eb_new | 0 | 0 | 0 | 0 | 0 | 2 | 5disc: world_ebullet_draw.gd:168, world_ebullet_draw.gd:176 |
| world_tells_draw · _tear_zone | 2 | 0 | 0 | 0 | 0 | 1 | 5disc: world_tells_draw.gd:89 |
| paranoia_combo_draw · _hard_film | 1 | 1 | 0 | 1 | 0 | 0 | 4thin: paranoia_combo_draw.gd:380 |
| boss_beam · draw | 0 | 0 | 1 | 0 | 0 | 0 | 3: boss_beam.gd:89 |
| boss_beam · _tile | 0 | 0 | 1 | 0 | 0 | 0 | 3: boss_beam.gd:106 |
| boss_beam · _paths | 0 | 1 | 0 | 1 | 0 | 0 | 4thin: boss_beam.gd:183 |
| paranoia_combo_draw · _rush_lanes | 0 | 1 | 0 | 1 | 0 | 0 | 4thin: paranoia_combo_draw.gd:280 |
| boss_beam · _paranoia_ground | 0 | 0 | 0 | 1 | 0 | 0 | 4thin: boss_beam.gd:195 |
| boss_beam · _paranoia_top | 0 | 0 | 0 | 1 | 0 | 0 | 4thin: boss_beam.gd:211 |
| boss_beam · _web_ground | 0 | 0 | 0 | 1 | 0 | 0 | 4thin: boss_beam.gd:225 |
| boss_beam · _izumik_ground | 0 | 0 | 0 | 1 | 0 | 0 | 4thin: boss_beam.gd:267 |
| paranoia_combo_draw · _emit_tells | 0 | 0 | 0 | 1 | 0 | 0 | 4thin: paranoia_combo_draw.gd:184 |
| paranoia_combo_draw · _tide_tell | 0 | 0 | 0 | 1 | 0 | 0 | 4thin: paranoia_combo_draw.gd:221 |
| boss_beam · _shields | 0 | 1 | 0 | 0 | 0 | 0 | — |
| ground_crack | 0 | 1 | 0 | 0 | 0 | 0 | — |
| laser_draw | 0 | 1 | 0 | 0 | 0 | 0 | — |

### (c) 萨米 Boss 与 sami 特效

| 归属 | 1圆 | 1多边形 | 3 | 4细 | 4发丝 | 5盘 | 3/4细/5 的位置（file:line） |
|---|---|---|---|---|---|---|---|
| cresson | 6 | 0 | 0 | 1 | 0 | 5 | 4thin: cresson.gd:672<br>5disc: cresson.gd:674, cresson.gd:687, cresson.gd:688, cresson.gd:706, cresson.gd:707 |
| vine | 6 | 0 | 0 | 2 | 0 | 3 | 4thin: vine.gd:586, vine.gd:594<br>5disc: vine.gd:585, vine.gd:588, vine.gd:596 |
| mech_fx · _own_bullets | 8 | 7 | 0 | 0 | 0 | 0 | — |
| lead | 4 | 0 | 0 | 0 | 0 | 3 | 5disc: lead.gd:427, lead.gd:430, lead.gd:439 |
| mech_fx · _blade_ground | 3 | 1 | 0 | 0 | 0 | 3 | 5disc: mech_fx.gd:1258, mech_fx.gd:1259, mech_fx.gd:1260 |
| shaman | 5 | 0 | 0 | 0 | 0 | 2 | 5disc: shaman.gd:524, shaman.gd:579 |
| mech_kingdom | 3 | 0 | 0 | 1 | 0 | 2 | 4thin: mech_kingdom.gd:413<br>5disc: mech_kingdom.gd:402, mech_kingdom.gd:403 |
| twin | 4 | 1 | 0 | 0 | 0 | 2 | 5disc: twin.gd:819, twin.gd:820 |
| will | 4 | 0 | 0 | 0 | 0 | 2 | 5disc: will.gd:670, will.gd:672 |
| blade | 3 | 1 | 0 | 0 | 0 | 2 | 5disc: blade.gd:773, blade.gd:810 |
| mech_fx · _big_slash2 | 0 | 0 | 2 | 0 | 0 | 0 | 3: mech_fx.gd:6225, mech_fx.gd:6229 |
| mech_fx · _fin_bullet | 2 | 7 | 0 | 0 | 0 | 0 | — |
| mech_fx · _collapse_hole | 2 | 0 | 0 | 0 | 0 | 1 | 5disc: mech_fx.gd:6958 |
| mech_cold | 1 | 0 | 0 | 0 | 0 | 1 | 5disc: mech_cold.gd:171 |
| mech_fx · draw_front | 0 | 0 | 1 | 0 | 0 | 0 | 3: mech_fx.gd:518 |
| mech_fx · _band | 0 | 0 | 1 | 0 | 0 | 0 | 3: mech_fx.gd:977 |
| mech_fx · _band_tex | 0 | 0 | 1 | 0 | 0 | 0 | 3: mech_fx.gd:2033 |
| mech_fx · _draw_shards | 0 | 0 | 1 | 0 | 0 | 0 | 3: mech_fx.gd:3102 |
| mech_fx · _fin_front | 1 | 0 | 0 | 0 | 0 | 1 | 5disc: mech_fx.gd:3826 |
| mech_fx · _draw_shades | 0 | 0 | 1 | 0 | 0 | 0 | 3: mech_fx.gd:6647 |
| mech_fx · _crack | 0 | 0 | 0 | 1 | 0 | 0 | 4thin: mech_fx.gd:1075 |
| mech_fx · _kingdom_draw | 0 | 0 | 0 | 1 | 0 | 0 | 4thin: mech_fx.gd:1871 |
| mech_fx · _draw_white_flash | 0 | 0 | 0 | 0 | 0 | 1 | 5disc: mech_fx.gd:4020 |
| mech_fx · _stand_blade | 0 | 4 | 0 | 0 | 0 | 0 | — |
| mech_fx · _pillar | 0 | 3 | 0 | 0 | 0 | 0 | — |
| mech_fx · _long_wave_shape | 0 | 2 | 0 | 0 | 0 | 0 | — |
| mech_foes | 0 | 1 | 0 | 0 | 0 | 0 | — |
| mech_fx · _will_quake | 0 | 1 | 0 | 0 | 0 | 0 | — |
| mech_fx · _dither_poly | 0 | 1 | 0 | 0 | 0 | 0 | — |
| mech_fx · _sundial | 0 | 1 | 0 | 0 | 0 | 0 | — |
| mech_sand | 0 | 1 | 0 | 0 | 0 | 0 | — |
