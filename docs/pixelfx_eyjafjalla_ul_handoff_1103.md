# 艾雅法拉 pixelfx 放开版候选（11-03）

分支：`codex/pixelfx-ul-eyjafjalla`；起点 `6a3a4b24d`。未提交、未合入，未获用户视觉验收。当前交付为核心 / 装饰双层版；此前单层录像不适用于当前候选。

> 新规则暂停：按 `pixelfx_shape_rule_1103.md`，当前动画不再作为可验收交付，停止新增动画/录像。几何审计、五张未批准1位本作设计轮廓、独立判定包络与E0/E1/E2成长关键帧、来源与不匹配项见 `docs/pixelfx_eyjafjalla_shape_review_1103.md`；原作FX缺失不阻塞；等待先确认本作设计轮廓及成长区分。新三档预算900KB/300KB，尚未重建三档动画。

## 当前内容

- 四份源码：`tools/pixelfx_fx/{impacts,projectiles,fire}/ak-eyjafjalla-ul-*.js`，对应普通/点燃爆点、岩浆弹体、裂口喷泉、持续熔缝池。沿用本地 PRTS 参照 `art/reference/prts/eyjafjalla/idle_f00.png` 与 `house.js OP.eyjafjalla` 暖橙梯度，不改角色本体。
- 按 `Claude outputs/pixelfx_layer_rule_1103.md` 输出：targets 全部 `layers:true`，源码以 `opts.layer` 分流。core 保留弹头、爆点主体与首帧白热芯、喷泉火舌、地面熔缝；deco 放拖尾、光晕、飞散碎块、火星和烟。
- 每招式两层同画布、原点、帧数与 fps。`impact/ignite/fountain/bolt/pool` 的 `_tm` core 与第一种子队长 core 逐像素 RGBA 相同，只有 deco 余韵缩短并以透明帧补齐。
- 全档 **28 PNG，214,606 bytes**（core/deco 各14张）；低档 **10 PNG，62,634 bytes**（core/deco 各5张）。全部为调色板 PNG，不出 @2x 或独立 glow 条；光晕属于 deco。
- 低档按 `pixelfx_web_lo_rule_1103.md` 从第一种子队长版最近时间抽到15fps，不带变体或队友专用条。`tools/pixelfx_eyjafjalla_low.py` 同时生成两层，源帧逐像素一致；低档清单在 `build/eyja_low/manifest.json`。

## 接入

- `seg_eyjafjalla.gd` 接管普通/S2/精二低抛/喷发弹体、爆点、技能起手 hook、引燃爆点、持续熔池与喷发脚下提示。熔池使用 pixelfx `fire/_lib` 的 `noiseFor` / `looped` / `ember`；160×112，原点(80,56)，32帧20fps循环，低档24帧15fps。细熔缝与稀疏余烬保留地面空隙，替代厚填充圆和正弦环。
- `ult_moves_b.gd` 仅艾雅段使用分层火山弹、爆点、喷泉与熔池。新版喷发视觉函数跳过旧填充椭圆/地壳环/通用粒子家具。伤害语句、判定循环和时刻、玩法随机数未改；关闭新版的旧画面路径保留。
- 本地 `ey_px_ul_tex` 与 `_ey_ul_tex` 支持第四个 `layer` 参数。web 或 `fx/px_ul_lo=1` 选择 `_lo`，其他情况按种子/队友选全档；同一次画面先画 deco 再画 core。
- `fx/px_deco_k` 缺省1，缩放本段装饰层透明度、新爆点实时火星数量、旧实时火星发射密度、终结技浮石与震屏；0时这些装饰不生成。本人 core 在调用处不因该系数降透明度，但共享渲染器仍有下述限制。
- 普通/技能实时火星基数8/14；队长命中后且附近仍有存活敌人时调用0.05/0.075秒定格，空放不定格。最后一击杀光目标时保守不触发。

## 已检查与未完成

- 主会话 `pixelfx_verify_layers.py` 已通过：全低档体积、两层尺寸/帧数一致、tm core像素一致、低档源帧像素一致、全部 import 的 `fix_alpha_border=false`。
- 人工看过 `build/eyja_layer_contact.png`：关闭 deco 后弹头、命中主体、喷泉与熔缝仍可辨。需通过实机录像继续确认地面对比度、缩放及完整构图；展示段必须包含 `fx/px_deco_k=0`。
- 经 `godot_runner.py`、headless/Dummy 的分层导入与2帧启动均无 SCRIPT ERROR / Parse Error，日志 `build/eyja_layer_import_final.log`、`build/eyja_layer_sanity.log`。主会话另报实际12阶段录制场景 sanity 已通过。
- 云端 `check.py --auto`、后期560秒与终结技同种子 TRACE 比较尚未运行。提交后由协调人推分支跑云端。分层验收录像与最终网页包检查未完成，不代表用户验收通过。

## 协调人需统一处理

1. 无 ob_core 分发行：艾雅不走近战形状入口。
2. `data_operator._release_skill` 最末通用起手画面段需先调 `SegEyjafjalla.ey_px_skill_start(self, i)`，返回 true 时跳过通用 ring 与 `ObFx.fx_play(sb.fx)`。本人 seg 无法拦截共享段，未改共享文件。
3. **共享渲染器限制**：`world.gd` 的 sprite 路径仍执行 `scol *= fdim`；`fx_dim` 来自拥挤时的 `declutter.dim_floor`。因此本人虽以白色调制传入 core，拥挤场景仍可能在共享层被削暗。协调人应为 core 加明确的保亮通路，拥挤削减应用到 deco；本分支未伪装 enemy 标签，也未改共享渲染器。
4. **共享装饰限制**：通用终结技 stage / windup 的 grains 不在本段控制范围，尚需协调人在共享位置接入 deco 系数，保证 `fx/px_deco_k=0` 时一并关闭。
5. 样板 `vfx.stop` 实时限频默认0.5秒，与 docs242 要求1.5秒有差异，需统一确认；本人沿用原接口。
6. 合入时将本地取名 helper 统一为 `vfx.px_ul_tex`；共享导出器由主会话提交一次，本分支不提交其副本。重新生成 `index.json`，不提交本地索引；录制工具/测试场景由主会话负责，不纳入艾雅提交。
7. 网页导出排除全档由协调人统一改 `export_presets.cfg` 并验包，本分支不改该文件。
