> 本轮方向已撤回，不可接入。用户要求本作机制和旧版视觉作为返工约束；下文仅保留上一轮技术记录。

# 推进之王 E2 S2「跃空锤」试制交付

状态：待用户静态审阅，未接runtime。不扩展其他技能/E0/E1，不改共享house/exporter/checker或游戏代码。

![同招新旧静态重建](../tools/pixelfx_fx/ref/siege_e2_trial_compare.png)
![三范围峰值与队友余韵](../tools/pixelfx_fx/ref/siege_e2_trial_variants.png)

## 几何、范围与命名

judge读取当前JSON base.s2_r=110，span=2*pi，地面check_sy=0.55。三个可交接base为 `fx_siege_ul_s2`、`fx_siege_ul_s2_r25`、`fx_siege_ul_s2_r50`，再由五参px_ul_tex追加_e2[2][_tm][_deco][_lo]，如_e22是_e2+第二种子，不是E22。

每源像素4世界px，交协调人使用int_scale(4)=4；实际判定110/137.5/165，烤制半径28/34/41px，显示112/136/164，整数格误差+2/−1.5/−1世界px。不得用一般默认2倍缩放本试制。三档就近选档，档内整数格；deco以后可连续缩放，当前对照保持同档同倍数。

ref来自自绘siege_s2_slam，裁后origin[111,61]；refMask使用该外部/内部原点，按raster_radius/source_radius映射到新画布原点[88,68]。锤头、主地裂与断边贴实际落点，不以图中心代替真实原点。原始图只参照、没有复制或直接二值化。

PNG是逐帧紧裁打包；需要读取 `game/data/px_frames.json` 的本人24条，不可按整张等宽切。各帧[x,y,w,h,ax,ay]的ax/ay含裁切变换。原始176×112画布所有非空帧四边均有余量，三档、变体和tm/low都验证没有碰原画布边界；低档每帧≤192、10帧。共享导出去掉末尾全空帧，未补透明尾。

## 视觉与颜色

亲看core+deco、core-only、三范围峰值与队友尾长。当前deco圆形仅是较轻的局部柔光，先画于核心下方，不是实心范围盘；已把内部填充与光晕放deco，关掉它仍有锤头、地裂及单道不规则断边。甩出石屑无等距角阵。core用空间noise碎裂，不做整片棋盘透明。首帧白热、第2帧降档、第3帧回中段。

实际使用house.OP.siege七阶（比较图底部直接读取）：#444136 / #826e42 / #c19a4d / #ffc759 / #ffdb93 / #ffeecd / #ffffff。palette_src是build/prts_ref/_colors/siege.png，其中标明非肤色金棕头发#B48B59、灰色锤头#464646；当前house主阶#FFC759与金棕同色系，但亮度/饱和度更高，**不是逐色相符或已确认设定色**。灰色武器不用于主色统计。共享OP未改，最终色阶由协调人统一核对。

## 同招旧版对照的证据边界

旧S2没有独立完整帧条，按当前 `_h4_slam`、`character.draw_pfx`、`render/ground_crack.gd` 与 `seg_siege.h4_pillar` 参数静态重建：伤害r110、地裂r110×0.8=88、n10、life0.55、位置y+2、地面y×0.55；光柱life0.38，H=150*min(1,k*4)、w=30*(1-k*0.8)；起手glow r34/life0.16。默认render/hit_rings=0，所以旧S2的非keep环不画；不拿别招的旧PNG冒充。

Python固定seed13重建不等于Godot位置hash/PCG；随机裂纹布局只是同参数示意，不宣称像素一致。省略角色动作、敌人、扬尘、随机火星、optical/总降噪与公共反馈；比较图明确标了非实机截图和这些省略。所有新旧图共用世界坐标、实际落点和比例，没有缩小旧图来放大差异。

## 检查、队友与预算

共享导出器先过矩阵、反预乘、四禁图和显存门禁，再按px_frames还原量化后的24PNG跑共享checker，全部PASS，无check_skip。日志build/siege_s2_trial/export_check.log；可交付复核结果ref/siege_e2_trial_checks.txt；manifest记录所有PNG哈希、范围误差和尾长数据。

队友core所有非空帧与队长首种子逐像素、尺寸、锚点相同；仅deco余韵减半，初始峰alpha均255。没有统一降低队友透明度；没有为满足核心时间轴添加空白尾帧。

预算实数：{"full_bytes": 52655, "low_bytes": 15584, "full_vram_bytes": 1897712, "low_vram_bytes": 518120}。本技能全档约51.4KiB、低档约15.2KiB；不是整人余下技能或全队4MiB验收。

队友尾长原始数据：{"fx_siege_ul_s2_e2_deco": {"last_visible_frame": 12, "fps": 20.0, "first_frame_peak_alpha": 255}, "fx_siege_ul_s2_e2_tm_deco": {"last_visible_frame": 6, "fps": 20.0, "first_frame_peak_alpha": 255}}。

## 供协调人登记的V6_FRAMES行

仅交接，不修改art.gd：

```gdscript
"fx_siege_ul_s2_e2": [13, 20.0],   # 680x32，2.1 KB，显存 0.08 MB（打包）
"fx_siege_ul_s2_e2_lo": [10, 15.0],   # 510x32，1.8 KB，显存 0.06 MB（打包）
"fx_siege_ul_s2_e2_deco": [13, 20.0],   # 552x35，3.2 KB，显存 0.07 MB（打包）
"fx_siege_ul_s2_e2_deco_lo": [10, 15.0],   # 410x35，2.7 KB，显存 0.05 MB（打包）
"fx_siege_ul_s2_e22": [12, 20.0],   # 585x32，2.0 KB，显存 0.07 MB（打包）
"fx_siege_ul_s2_e22_deco": [12, 20.0],   # 613x32，3.1 KB，显存 0.07 MB（打包）
"fx_siege_ul_s2_e2_tm": [12, 20.0],   # 680x32，2.1 KB，显存 0.08 MB（打包）
"fx_siege_ul_s2_e2_tm_deco": [12, 20.0],   # 242x32，2.6 KB，显存 0.03 MB（打包）
"fx_siege_ul_s2_r25_e2": [13, 20.0],   # 768x38，2.2 KB，显存 0.11 MB（打包）
"fx_siege_ul_s2_r25_e2_lo": [10, 15.0],   # 568x38，2.0 KB，显存 0.08 MB（打包）
"fx_siege_ul_s2_r25_e2_deco": [13, 20.0],   # 631x38，3.6 KB，显存 0.09 MB（打包）
"fx_siege_ul_s2_r25_e2_deco_lo": [10, 15.0],   # 472x38，3.1 KB，显存 0.07 MB（打包）
"fx_siege_ul_s2_r25_e22": [12, 20.0],   # 751x38，2.2 KB，显存 0.11 MB（打包）
"fx_siege_ul_s2_r25_e22_deco": [12, 20.0],   # 669x38，3.6 KB，显存 0.10 MB（打包）
"fx_siege_ul_s2_r25_e2_tm": [12, 20.0],   # 768x38，2.2 KB，显存 0.11 MB（打包）
"fx_siege_ul_s2_r25_e2_tm_deco": [12, 20.0],   # 278x38，3.0 KB，显存 0.04 MB（打包）
"fx_siege_ul_s2_r50_e2": [13, 20.0],   # 979x46，2.6 KB，显存 0.17 MB（打包）
"fx_siege_ul_s2_r50_e2_lo": [10, 15.0],   # 735x46，2.2 KB，显存 0.13 MB（打包）
"fx_siege_ul_s2_r50_e2_deco": [13, 20.0],   # 736x46，4.1 KB，显存 0.13 MB（打包）
"fx_siege_ul_s2_r50_e2_deco_lo": [10, 15.0],   # 555x46，3.5 KB，显存 0.10 MB（打包）
"fx_siege_ul_s2_r50_e22": [12, 20.0],   # 897x46，2.6 KB，显存 0.16 MB（打包）
"fx_siege_ul_s2_r50_e22_deco": [12, 20.0],   # 840x46，4.2 KB，显存 0.15 MB（打包）
"fx_siege_ul_s2_r50_e2_tm": [12, 20.0],   # 979x46，2.6 KB，显存 0.17 MB（打包）
"fx_siege_ul_s2_r50_e2_tm_deco": [12, 20.0],   # 322x46，3.4 KB，显存 0.06 MB（打包）
```

复现：`D:/Anaconda/python.exe tools/pixelfx_siege_s2_trial.py`，仅使用本工作树build/pixelfx隔离库；`--review-only`重建比较与验证。未跑Godot、TRACE、录像，未改runtime或自动接入。
