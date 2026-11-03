> 本轮方向已撤回，不可接入。用户要求本作机制和旧版视觉作为返工约束；下文仅保留上一轮技术记录。

# 艾丽妮 E2 S2「裂潮」试制交付

状态：待用户静态审阅，未接runtime。仅本人的JS、targets试制文件、PNG、自动px_frames条目与审阅材料；不涉及E0/E1或其他招式。

![同招新旧静态对照](../tools/pixelfx_fx/ref/irene_e2_trial_compare.png)
![三范围峰值和队友余韵](../tools/pixelfx_fx/ref/irene_e2_trial_variants.png)

## 判定与原点

`targets_irene_ul_trial.json` judge读取radius_world=len*s2_reach=198.9、span=2*s2_half=1.6。范围base挑档表：`fx_irene_ul_s2`（1.0）、`fx_irene_ul_s2_r25`（1.25）、`fx_irene_ul_s2_r50`（1.5），范围后再接`_e2[2][_tm][_deco][_lo]`。例如`_e22`是`_e2`+变体2，非新档位。

每源像素4世界px，交协调人使用int_scale(4)=4；三档烤制半径50/62/75px，世界200/248/300，误差+1.1/−0.625/+1.65世界px，均在±2内。不能沿用一般默认2倍而把此素材缩小一半。坐标原点为实际判定org=o.pos+(0,-10)。

裁后ref原点[-76,68]在图外，JS按ref.ox/oy逆变换，再按真实扇角及每角外缘做极坐标归一化；不当成图像中心。源码只在refMask内部画刀身。像素烤制和实际判定的差仅为上述整数格量化，未更改玩法参数。

core/deco逐帧分别紧裁，所有锚点必须读自动生成`game/data/px_frames.json`的本人24条，不可再按整张等宽切。表内每帧[x,y,w,h,ax,ay]的ax/ay是局部原点，允许画外。终止空帧已由共享导出去除，没有为tm补透明尾帧。

## 视觉与颜色

已亲看初稿和noise修订稿。t=.4原来的整片棋盘透明改为空间noise分片消散。关装饰时仍保留真实扇向刀身；第一帧白热、第二帧降档，第三帧归中色。装饰是稀疏不规则碎光和短光晕，不含玩法或公共暴击提示。

实际palette只读house.OP.irene，7阶色块已画在比较图底部。其粉紫与palette_src=build/ark_ref/irene/irene_hit.png的金色倾向不同，**待协调人统一**，本试制没有自行改共享house或复制原图。原始素材只作为视觉参照，自绘ref不含原始像素。

供协调人核对的**未批准建议行**（不直接修改house）：`irene: ["#393000", "#655b20", "#958c52", "#c6c79c", "#dcdcb8", "#f0eed4", "#ffffff"]`。原图透明区有高饱和黄，不能算主色；只统计alpha>128的可见像素，暗金#393000出现122次，亮段#C6C79C出现8次，其余阶为此基础上的审阅插值，不冒称每阶都是原图取样或已确认设定色。需要协调人同时核对该参考的皮肤归属后决定共享调整。

同招旧图来自_h3_cleave_fx真正默认的fx_slash_heavy_rose（不是E2finisher的fx_irene_crescent_wide）。按旧代码r/28、hires校正及位置(0.32r,-14)原样静态重建；新旧共用世界尺度、判定原点和时间。图非实机截图，省略角色、敌人、旧随机火星及公共反馈，省略已标明，不伪称完整旧技能录像。

## 检查与预算

共享exporter完成矩阵、反预乘、四禁图及显存门禁；随后按px_frames还原量化后的24张PNG再跑共享checker，全部PASS，无check_skip。日志在`build/irene_s2_trial/export_check.log`；可提交结果在`ref/irene_e2_trial_checks.txt`。低档均≤12帧，每个还原画布≤192px。

队友核心全部非空帧与队长首种子逐像素、原点、尺寸一致；仅装饰尾短。基础deco最后可见帧12/20fps=0.60s，tm为6/20fps=0.30s；初始峰值alpha均255，未统一降透明度。验证数据及全部PNG哈希见`irene_e2_trial_manifest.json`。

预算实数：{"full_bytes": 53564, "low_bytes": 16350, "full_vram_bytes": 1503568, "low_vram_bytes": 415932}。全档总计约52.3KiB，低档约16.0KiB；这是本技能三范围档，不代表全队4MiB或整人其他技能已验收。

## 供协调人登记的V6_FRAMES行

仅交接，不直接修改art.gd：

```gdscript
"fx_irene_ul_s2_e2": [13, 20.0],   # 180x69，1.8 KB，显存 0.05 MB（打包）
"fx_irene_ul_s2_e2_lo": [10, 15.0],   # 134x69，1.7 KB，显存 0.04 MB（打包）
"fx_irene_ul_s2_e2_deco": [13, 20.0],   # 289x61，3.2 KB，显存 0.07 MB（打包）
"fx_irene_ul_s2_e2_deco_lo": [10, 15.0],   # 215x61，2.8 KB，显存 0.05 MB（打包）
"fx_irene_ul_s2_e22": [11, 20.0],   # 196x69，1.7 KB，显存 0.05 MB（打包）
"fx_irene_ul_s2_e22_deco": [11, 20.0],   # 232x68，3.0 KB，显存 0.06 MB（打包）
"fx_irene_ul_s2_e2_tm": [11, 20.0],   # 180x69，1.8 KB，显存 0.05 MB（打包）
"fx_irene_ul_s2_e2_tm_deco": [11, 20.0],   # 151x58，2.8 KB，显存 0.03 MB（打包）
"fx_irene_ul_s2_r25_e2": [13, 20.0],   # 244x85，2.0 KB，显存 0.08 MB（打包）
"fx_irene_ul_s2_r25_e2_lo": [10, 15.0],   # 180x85，1.9 KB，显存 0.06 MB（打包）
"fx_irene_ul_s2_r25_e2_deco": [13, 20.0],   # 335x74，4.4 KB，显存 0.09 MB（打包）
"fx_irene_ul_s2_r25_e2_deco_lo": [10, 15.0],   # 258x74，3.8 KB，显存 0.07 MB（打包）
"fx_irene_ul_s2_r25_e22": [12, 20.0],   # 223x85，1.9 KB，显存 0.07 MB（打包）
"fx_irene_ul_s2_r25_e22_deco": [12, 20.0],   # 290x83，4.3 KB，显存 0.09 MB（打包）
"fx_irene_ul_s2_r25_e2_tm": [11, 20.0],   # 244x85，2.0 KB，显存 0.08 MB（打包）
"fx_irene_ul_s2_r25_e2_tm_deco": [11, 20.0],   # 185x73，4.0 KB，显存 0.05 MB（打包）
"fx_irene_ul_s2_r50_e2": [12, 20.0],   # 281x102，2.2 KB，显存 0.11 MB（打包）
"fx_irene_ul_s2_r50_e2_lo": [9, 15.0],   # 210x102，2.0 KB，显存 0.08 MB（打包）
"fx_irene_ul_s2_r50_e2_deco": [12, 20.0],   # 385x89，4.6 KB，显存 0.13 MB（打包）
"fx_irene_ul_s2_r50_e2_deco_lo": [9, 15.0],   # 290x89，3.9 KB，显存 0.10 MB（打包）
"fx_irene_ul_s2_r50_e22": [12, 20.0],   # 299x102，2.2 KB，显存 0.12 MB（打包）
"fx_irene_ul_s2_r50_e22_deco": [12, 20.0],   # 327x99，4.2 KB，显存 0.12 MB（打包）
"fx_irene_ul_s2_r50_e2_tm": [12, 20.0],   # 281x102，2.2 KB，显存 0.11 MB（打包）
"fx_irene_ul_s2_r50_e2_tm_deco": [12, 20.0],   # 213x85，3.9 KB，显存 0.07 MB（打包）
```

复现：`D:/Anaconda/python.exe tools/pixelfx_irene_s2_trial.py`；库在本工作树build/pixelfx，src/tools从主目录只读复制，不写共享库。`--review-only`只重建对照与验证。未跑Godot、TRACE或录像。后续先用户审本技能，不自行扩展其他招式。
