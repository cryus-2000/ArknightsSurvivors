> **成长补充：只新增静态三档关键姿势与组合审查，未实现三档动画。新预算全档900KB／低档300KB取代旧阈值。审查入口：`tools/pixelfx_fx/ref/mizuki_growth_review_1103.md`。PRTS缺失的FX已按本作草图标注，不以参照缺失作为阻塞。**

> **最新状态：形状规范前置审查中，暂停动画FX实现/导出/录像。下列分层候选尚不满足新形状规则；旧检查不是形状验收。静态审查包：`tools/pixelfx_fx/ref/mizuki_shape_audit_1103.md`。`game/art/index.json`仅本地、不提交。**

# 水月 pixelfx 放开版 · 11-03 分层候选交接

状态：分层素材与本人视觉接入候选，尚未提交；用户视觉验收、正式云端检查与网页装包待完成。旧单层录像失效，需要重录。

## 分支与范围

- `codex/pixelfx-ul-mizuki`，起点 `6a3a4b24d`；本工作树 `E:/ArknightsSurvivors/.worktrees/codex-pixelfx-ul-mizuki`。
- 自有源码：`tools/pixelfx_fx/melee/ak-mizuki-ul-sweep.js`、`water/ak-mizuki-ul-tendril.js`、`water/ak-mizuki-ul-bloom.js`；目标 `targets_mizuki_ul.json`。
- `seg_mizuki.gd` 普攻/三技能/触手视觉；`ult_moves_b.gd` 仅水月视觉段；`art.gd` 仅水月登记；`tools/pixelfx_mizuki_low.py` 双层最近时间抽帧。
- 为完整削掉水母旧装饰，仅在水月段增加两个本地视觉函数 `_mz_ul_jelly_start/step`，沿用 FC 常量与 PF 工具，保留水母位置/动作/时间/字典键。ON 调本地分层版，OFF 仍调 FC 原函数。未改共享 FC/vfx/ob_core、角色动作、伤害、目标、位移、玩法计时或玩法 RNG。
- `tools/pixelfx_export.py` 是主会话提供的共享分层导出支持；`index.json` 仅本地重建、不提交。

## 分层规范

依据 `Claude outputs/pixelfx_layer_rule_1103.md` 与 `pixelfx_web_lo_rule_1103.md`。

- `opts.layer="core"/"deco"`；targets 全部 `layers:true`、保留作者画布和完整时间线，不独立裁边/裁尾。
- core：白热首帧、伞刃/范围边缘、完整触手主体、爆发膜冠边缘与压缩白芯。deco：伞刃/膜冠内部、甩出水滴、光晕。核心单独看仍保留方向与落点。
- `_tm` 核心与第一种子队长核心逐字节相同；仅 deco 提前半程结束，余下帧透明补齐，画布/帧数/fps 完全一致。透明度不另降。
- 局部 helper `mz_px_ul_tex(base, variant, teammate, layer="core")`：0=base，正值=base2；web 或 `fx/px_ul_lo=1` 忽略变体和队友，core 返回 `_lo`，deco 返回 `_deco_lo`。主会话合入时可统一换共享 helper。
- 运行时变体只抽取一次，先 deco 后 core，共享位置/缩放/朝向/翻转。core tint 始终白色 alpha1。`fx/px_deco_k` 缺省1，0关闭装饰；同时控制新增motes、已有水月sparks、cast flash/shake、水母颗粒/暗斑/压暗/光环。已有水母本体姿态与显隐曲线保留。
- 伞刃画布240×240、触手112×176、爆发420×300（origin210,165）。双层同原点。伞刃/触手17帧20fps，爆发29帧20fps，含透明补尾。

## 文件与体积

- 全档36张PNG（core+deco，第一/第二种子/队友）：**342,640 bytes（334.61 KiB）**，旧单档统计，三档预算按900KB。
- 低档12张PNG（6招式×2层）：**95,870 bytes（93.62 KiB）**，旧单档统计，三档预算按300KB。伞刃/触手13帧15fps，爆发22帧15fps。
- 全部调色板PNG，含透明；每个 `.import` 的 `process/fix_alpha_border=false`。
- 低档从全档第一种子PNG按最近时间抽帧，每个RGBA像素与对应源帧逐字节一致；manifest：`build/mizuki_low_1103/manifest.json`。
- `art.gd` 每条core/deco/full/low均独立登记。

## 已验证与待验

- 36张全档/12张低档画布与层间时间线一致、队友核心字节一致、PNG调色板/透明信息检查通过；低档抽帧RGBA逐帧一致。
- core-only contact：`build/mizuki_core_layers_contact.png`，已人工查看；独立伞刃方向、触手轮廓、非对称爆发膜冠保留。早期单层4轮迭代记录在 `build/mizuki_round1/` 至 `round4/`，不能替代本轮实机视觉验收。
- 分层无头Dummy导入通过：timeout=False、SCRIPT/Parse errors=[]；`build/mizuki_layers_import.log`；最终加宽刀身后再次导入同样通过，日志 `build/mizuki_layers_import_final.log`。
- 分层低档+core-only短sanity：runner/headless/Dummy、seed13、水月、maxprog+sptest、3秒、ON+low+deco0，timeout=False、SCRIPT/Parse errors=[]；日志 `build/mizuki_layers_coreonly_sanity.log`。退出有ObjectDB/资源/PagedAllocator泄漏提示，来源未核实。该短检查不证明全部招式/完整战斗或TRACE等价。
- 尚未执行云端 `check.py --auto --jobs 3`、seed13后期560秒及maxprog终结技TRACE开关对比，不能宣称TRACE一致。提交后由协调人推分支并云端跑。
- 验收需重录新版：每招2次展示、每招另用 `fx/px_deco_k=0` 展示1次、45秒后期满编实战；另录低档展示段。用户未认可视觉前不等于正式交付，不铺余下八人。
- 网页排除全档由协调人改 `export_presets.cfg`；本分支未改。共享 stop 真实秒限频仍需主会话按总规范确认。

- 共享限制：world 的 sprite scol 仍乘拥挤度 fx_dim，故局部core alpha1仍会被共享层压暗；协调人需给核心明确绕过crowd dim的接口，不能借用敌人标记。公共终结技stage/windup grains也需协调人接deco_k。
- 主会话报告分层12stage sanity exit0（含core-only）；本工作树未重复跑长测试。最后方向伞刃core保留65%刀身，mirage仅保留范围边缘；其余内部移入deco，合成图元不变。
