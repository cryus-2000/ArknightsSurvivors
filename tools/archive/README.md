# 归档的旧工具和旧测试

> 2026-12-29 从 `tools/` 和 `game/tests/` 移来（docs/465 第一步）。没有删，历史也都在。

**为什么在这里**：12 月以后没人动过、代码和文档里也没有一处提到的一次性工具；没有哪项检查会跑的旧测试和截图场景。
反过来，代码注释或数据里写着「这张图是它生成的」的，都留在原处。

**要用怎么办**：先搬回原处再跑。它们按原来的位置算仓库根目录，测试场景写的是 `res://tests/…`，在这里直接跑不起来。

```bash
git mv tools/archive/<名字>.py tools/<名字>.py
git mv tools/archive/tests/<名字>.gd tools/archive/tests/<名字>.gd.uid tools/archive/tests/<名字>.tscn game/tests/
```

旧文档里提到 `tools/<名字>.py` 或 `res://tests/<名字>.gd` 却找不到，多半就在这里。

## 工具（167 个）

| 文件 | 干什么的 | 最后改动 |
|---|---|---|
| `an_fine_rec.sh` | 安洁莉娜终结技三个版本的对照录像，云机上跑（原在 `tools/gcp/render_jobs/`）。旧的两版 12-30 删了，要比得拿两个提交 | 2026-11-07 |
| `atk_rate_table.py` | 攻速—实际出手频率对照表（docs/335）：20 名干员 × 攻速倍率 1 / 2 / 4，各打木桩 30 秒（技能关）， | 2026-11-12 |
| `b6_direct_ob.py` | B6 ②：生产代码里经门面的 OB.<名> / OpBlocks.<名> 改成直连定义所在的 blocks 文件。用法：python dir… | 2026-10-15 |
| `b6_fix_infer.py` | B6 ① 后处理：`var x := … _F().fn(…) …` 推断不了类型 → 按 fn 的返回类型写成 `var x: T = …… | 2026-10-15 |
| `b6_split_op_blocks.py` | B6 ①：把 op_blocks.gd 按段拆到 scripts/characters/blocks/，用继承链串起来，op_blocks.… | 2026-10-15 |
| `bal_audit.py` | balance 旋钮对账（docs/199）：扫描所有 Bal.v / Bal.vi 的「字面键 + 字面缺省值」读点，和 data/bal… | 2026-10-30 |
| `balance_audit_1110.py` | 全局数值体检（docs/331，11-10，只读不改数）。 | 2026-11-18 |
| `balance_compare_1111.py` | docs/331 §8 改后对照（11-11）：改前 / 改后 balance_run 结果按实现（placebo）分组，比胜率、死亡分布、… | 2026-11-11 |
| `beacon_sweep_ab.sh` | 灯标驱散环新旧两种画法同帧对照，云机上跑（原在 `tools/gcp/render_jobs/`）。旧画法 12-30 删了，要比得拿两个提交 | 2026-11-08 |
| `boss_portraits_hand.py` | 手摆像素 Boss 头像（10-11，登场名片 boss_intro.gd CARDS[*].portrait 用；替代待机帧条第 0 帧的… | 2026-10-28 |
| `boss_target_probe.py` | 选敌排查（11-17「干员不打 Boss」）：同种子平衡局，按干员统计 Boss 在场期间打 Boss（含部件）的伤害占比。 | 2026-11-17 |
| `break_hit_rec.py` | 破绽命中音对照录像（10-28）：Boss 战实拍（骑士 Boss 刷在主控旁，--breakloop 每 4 秒给 Boss 开 3 秒破… | 2026-10-28 |
| `cleanup_local_1024.py` | 10-24 用户授权的本地清理：① 旧美术存档一份到仓库外 ② 删已合入 / 已废弃的工作树（跳过在用会话、有未提交改动的）③ 清 buil… | 2026-10-24 |
| `cmd_cue_rec.py` | 「冲锋号令·γ型」发动音对照录像（10-28）：同 seed 录三遍（每遍两段各 10 秒：推进之王 S1、德克萨斯 S2，各自作队友、--… | 2026-10-28 |
| `concept_contracts.py` | 危机合约式自选难度「潮汐合约」概念图（docs/68，2026-10-12 用户：「难度可以改成自选条目」「奖励暂时只给荣誉」）。 | 2026-10-12 |
| `concept_is3_levels.py` | 水月肉鸽式「潮位」难度阶梯概念图（docs/71，2026-10-12 用户：「修改成水月肉鸽的风格」，奖励只给荣誉）。 | 2026-10-12 |
| `concept_operator_ui.py` | 干员选择 / 干员图鉴 概念图（docs/58，2026-10-11）：参考《明日方舟》干员界面的版式，用本项目像素资产画 PNG。 | 2026-10-28 |
| `concept_title_ui_v4_sel.py` | T5a 选中色对照（docs/67 §11.7，2026-10-12 用户：「琥珀色是不是不太好看」）。 | 2026-10-12 |
| `concept_title_ui_v5.py` | T5a 精简版「T5s」概念图（docs/67 §12，2026-10-12 用户：「干员不要放大两倍，和背景接不上了，然后现在是不是有点元… | 2026-10-12 |
| `death_report.py` | 死因报告：读 balance_run.py / 云端批跑产出的 JSON（records[].data 为 BALANCE 整局记录）， | 2026-11-18 |
| `design_shots_1106.py` | docs/283 / 284 的实机取证截图（11-06，只读游戏、不改代码）：在 GCP（tools/gcp_render.py --jo… | 2026-11-06 |
| `dmg_curve_plot.py` | 普通怪一下伤害曲线 改前 / 改后同口径折线图（docs/194）：python tools/dmg_curve_plot.py [输出 p… | 2026-11-18 |
| `duck_stats_1111.py` | 鸭爵统计（docs/331 §9，11-11）：读 balance_run 结果里的 duck 遥测，比出场次数、打倒率、用时、受击次数、出… | 2026-11-11 |
| `elite_mark_v2_review.py` | 精英 / 小队头顶标识新旧两版的对比图（11-04，docs/244）：旧画法 12-31 已删，只能出现在这一侧的图；场景 `game/tests/elite_mark_v2_review` 还在跑，没有归档 | 2026-11-04 |
| `exu_pf_ab.sh` | 能天使「对空优先」几版的胜率配对（11-07，docs/298），云机上跑（原在 `tools/gcp/render_jobs/`）。没选用的几版 12-31 删了，脚本里的 `exu_prefer` 已经不起作用 | 2026-11-07 |
| `exu_pf_rec.sh` | 同上，图鉴演示里的对照录像，云机上跑（原在 `tools/gcp/render_jobs/`）。没选用的几版 12-31 删了，脚本里的 `exu_prefer` 已经不起作用 | 2026-11-06 |
| `exu_pf_run.sh` | 同上，实机对局里的对照录像，云机上跑（原在 `tools/gcp/render_jobs/`）。没选用的几版 12-31 删了，脚本里的 `exu_prefer` 已经不起作用 | 2026-11-07 |
| `fix_nova_cannon.py` | 两处修图（docs/41 记的 Codex v14/v15 可选项，10-11 自己做）： | 2026-10-28 |
| `gem_v2_review.py` | Run the gem regression and real-render review through the shared runne…（配套场景 `gem_v2_capture` 12-30 删了，要从历史里取） | 2026-11-04 |
| `gen_logos_glyphs.py` | 逻各斯「言」符文（art/requests/v17_codex_logos_glyphs.md，程序生成版，固定种子、可重复）。 | 2026-10-28 |
| `gen_sfx_ult_exusiai_px.py` | 能天使终结技转平面（docs/262 §11）的音效：口径 ult_brief §9「原版保留，原作音源可以用；只在明显刺耳或没有余音时调整… | 2026-11-07 |
| `gen_sfx_wd_proto.py` | 维什戴尔终结技原型两声（docs/360，11-17）：原作音源（build/ak_src，memory canon-audio-ok）拼接… | 2026-11-17 |
| `gl_s3_pop_rec.py` | 歌蕾蒂娅 S3 收尾小水爆（fx/gl_s3_pop，11-07 用户「S3 最后缺一个漩涡压缩之后小型爆炸的特效」）开 / 关对照： | 2026-11-06 |
| `horde_rec.py` | 大群收拢录像（docs/150）：开一个窗口局（走 godot_runner：屏外、静音、全机并发上限），快进到大群前几秒，逐帧存图，拼 1… | 2026-10-25 |
| `imagegen/medal_bake.py` | 蚀刻章章面：pixgen 原图 → 本作像素章面（11-08 用户「排版不要改，用生图工具来，只修改刻章」，docs/328）。 | 2026-11-08 |
| `imagegen/vreview_cmp.py` | vreview 新旧模型对比（docs/337）：同一批素材、同一检查单，逐模型跑，记录命中 / 误报 / 耗时 / token。 | 2026-11-12 |
| `irene_star_rec.py` | 艾丽妮 11-07 两项改动的新旧对照（图鉴演示 tests/elite_demo_shot.tscn，30 帧原速连存，GCP 虚拟机上跑… | 2026-11-06 |
| `lamp_tiers_rec.py` | 灯火三档对照录像（docs/222）：同一局里依次把灯火钉在 通明 100 → 暗淡 20 → 寂灭 0，各录 --secs 秒原速 30 … | 2026-11-02 |
| `late_fx_measure.py` | 后期特效控制诊断（docs/293）的本机量测：读 GCP late_fx_diag.sh 的截图（<阵容>_<层>/shot_<帧>.pn… | 2026-11-06 |
| `late_power_ab.py` | 后期打得动 A/B 汇总（docs/248）：开关 growth/late_shape 0 / 1 的配对对比。 | 2026-11-04 |
| `late_read2_ab.py` | 后期可读性第二批（docs/251）同 seed TRACE 对照：light_share / ground_ring_edge / cro… | 2026-11-04 |
| `late_read2_compare.py` | 后期可读性第二批（docs/251）开 / 关对照：拼并排图 + 分层量测。截图由 late_read2_shots.py shoot 产出。 | 2026-11-04 |
| `late_read2_shots.py` | 后期可读性第二批（docs/251：V4 light_share / V9 ground_ring_edge / V10 crowd_env… | 2026-11-04 |
| `late_read_ab.py` | 后期可读性第一批（docs/247）同 seed TRACE 对照：render/late_read 开 / 关（及 S2 两种方案）同一局… | 2026-11-04 |
| `late_read_compare.py` | 后期可读性第一批（docs/247）开 / 关对照：拼并排图，并按 docs/243 的分层量测重算前后对照。 | 2026-11-04 |
| `late_render_measure.py` | 后期画面分层量测（docs/221 §1 的量法，docs/226 用）：同 seed 分层重跑，每秒取 1 帧比较。 | 2026-11-02 |
| `late_render_rec.py` | 后期渲染层三件（docs/226）改前 / 改后对照录像：seed 13 A 组（德克萨斯 + 能天使 + 拉普兰德），原速 30 帧。 | 2026-11-02 |
| `leader_sil_shots.py` | 队长剪影（render/lead_sil，docs/226 §2）对照截图：同 seed 同帧，剪影开 / 关各录一遍，按队长屏幕坐标裁 2… | 2026-11-03 |
| `logos_s3_rec.py` | 逻各斯 S3「延异视阈」录像（10-28）：逻各斯当队长，--onlyskill=2 反复放 S3，原速 30 帧（--realtime），… | 2026-10-29 |
| `make_ui_weight_fonts.py` | 界面字重对照用字体（11-06 用户「这个字体有点丑，查一下明日方舟用的什么字体」→「做对照」）： | 2026-11-06 |
| `medic_gap.py` | 医疗差距诊断（docs/88）：只读 BALANCE 记录，不跑游戏。 | 2026-10-13 |
| `melee_impact_rec.py` | 近战打击感包（docs/246 §12，fx/melee_impact）开 / 关对照：GCP 虚拟机上跑（Linux，xvfb + ope… | 2026-11-07 |
| `melee_meat_gif.py` | 卡肉节奏示意 GIF（11-05 用户「我用德克萨斯打，没有卡肉感」；render/melee_impact.meat）：只用 Python… | 2026-11-05 |
| `midboss_spawn_rec.py` | 中期 Boss 在场照常刷怪录像（docs/177 §8 第 4 轮）：开窗口局（走 godot_runner：屏外、静音、全机并发上限），… | 2026-10-29 |
| `mimic_scream_rec.py` | 箱形恐鱼尖叫圈录像（10-28）：开局局内快进到 --at 秒，主控身边刷一只现形尖叫的箱形恐鱼，录 --secs 秒原速 30 帧。 | 2026-10-28 |
| `op_1x/patch_json.py` | 给干员 json 的 sprites 加 move_attack 槽（帧数 / 脚底同普攻），斯卡蒂普攻换新帧条（docs/128；make… | 2026-10-28 |
| `op_1x/sheet_1x.py` | 1 倍帧条对照图：每条一行，左 @2x 原条（缩半显示到同尺寸）、右 @1x，各取若干帧，脚底线标红。 | 2026-10-28 |
| `op_1x/test_face_export.py` | Focused regressions for 1x canvas preservation and legacy iris registr… | 2026-10-23 |
| `op_fx_audit_rec.py` | 全员干员特效自查录像（10-29）：每人一段（队长释放普攻 + 技能），原速 30 帧（--realtime），出 mp4 + 联系表。 | 2026-10-29 |
| `probes/ak_mock_shots.py` | 结算 / 寻访两屏静态样张（docs/125）：autotest --akmock=<屏>，桌面 1280×720 + 手机横屏 1480×… | 2026-10-22 |
| `probes/boss_act_videos.py` | Boss 逐幕演示 mp4（给用户在手机上看，docs/142b §9）：截图流程同 tools/probes/boss_act_gifs.… | 2026-10-25 |
| `probes/boss_proto_shots.py` | Boss 改版样板截图（docs/142b §9）：逐个开窗口局（走 godot_runner：副屏 / 屏幕外、静音、全机并发上限）， | 2026-10-25 |
| `probes/cam_zoom_sheet.py` | docs/112 对照图：把 build/camzoom/<标签>/shot_t*.png 拼成「整屏缩小 2×2」和「主控周围 1:1 裁… | 2026-10-21 |
| `probes/card_text_1106.py` | 卡牌文字排版对照（11-06 用户「卡牌上的文字也重新排版一下大小」）：实机截选卡 / 招募 / 商店 / 事件面板，在 GCP 上跑。 | 2026-11-06 |
| `probes/dash_body_tell_rec.py` | 小怪冲刺只靠身体预警（docs/139 §7.6）的后期对照：同 seed 同一局分别用 render/dash_tell_style 2 … | 2026-11-03 |
| `probes/defeat_outro_rec.py` | 失败退场慢动作录像（10-28 用户「被击败的瞬间慢动作，然后屏幕变暗接上结算画面」）：tests/outro_rec --crowd 逐帧… | 2026-10-28 |
| `probes/duck_chest_1109.py` | 鸭爵屏外 + 精英宝箱截图（11-09）：桌面 1280×720 / 手机横屏 844×390@2 / 956×440@2（含灵动岛 + 胶… | 2026-11-09 |
| `probes/enemy_animation_capture.py` | Capture the first five seconds of real enemy-demo AI; no all-moves cov… | 2026-11-18 |
| `probes/event_cg_pixel_draft.py` | docs/156 事件 CG 像素化草稿：D:/Anaconda/python.exe tools/probes/event_cg_pixe… | 2026-10-26 |
| `probes/event_layout_1108.py` | 事件页版式截图（11-08 用户 iPhone「事件页的排版不能跟电脑端一样吗？」）：桌面 1280×720 / 手机横屏 844×390@… | 2026-11-08 |
| `probes/fx_brighten.py` | 弱技能特效提亮（docs/127 FX-B3，10-23 用户：「你能尝试修改一下部分特效吗」）。 | 2026-10-23 |
| `probes/horde_banner_rec.py` | 大群横幅两段录屏（codex_task_gameplay_1022b §7 验收）：分股合围「海嗣注意到了你的存在……」与「大群来袭」（--… | 2026-10-23 |
| `probes/hud_console_1105p.py` | 指挥台三版式 · PRTS 终端版（用户 11-05「能不能再有点 prts 的设计感」）。 | 2026-11-05 |
| `probes/hud_console_1105r6.py` | 指挥台第六稿：第五稿 + 马灯换成手画像素版（用户 11-05「灯的 AI 感有点强」）。 | 2026-11-05 |
| `probes/hud_console_1105r6_modes.py` | 指挥台第六稿 · 四种小队指令对照（随行 / 突击 / 部署 / 集火）。用法同 hud_console_1105r6.py | 2026-11-05 |
| `probes/hud_skill_cd_1106.py` | docs/290 指挥台技能细格示意（11-06）：实机截图，在 GCP（tools/gcp_render.py --job custom）… | 2026-11-06 |
| `probes/lead_video.py` | 突出队长四个变体的 2×2 并排视频（docs/139 §11；用户在手机上看）。 | 2026-10-25 |
| `probes/look_palette.py` | 水月肉鸽配色对照（docs/139 §6）：截本作现状四景（满灯 / 弱灯 / 溟痕 / Boss），对原作参照与本作截图做同一套取色统计，… | 2026-10-24 |
| `probes/m3_badge_1106.py` | docs/298 指挥台 Mon3tr 小牌（11-06）：实机截图，在 GCP（tools/gcp_render.py --job cus… | 2026-11-06 |
| `probes/merchant_shots.py` | 商人局内截图（10-21 坎诺特重绘接入的改前改后对照）。 | 2026-10-21 |
| `probes/meta_tree_mock.py` | 认知塑造树视觉样图（docs/125 §8，10-22 用户反馈 build/ui_ref/meta_tree_feedback_1022.… | 2026-10-22 |
| `probes/meta_tree_mock2.py` | 认知塑造树样图第二轮 B2 / D2（docs/125 §8.7，10-22 用户：几何要「不规则」、流动要「无规则」，参考莱茵生命实验室图… | 2026-10-22 |
| `probes/mizuki_idle_resample.py` | 水月待机重采样（10-21 用户实测「待机最后一帧有问题」）。 | 2026-10-21 |
| `probes/onboard_card_1107.py` | docs/301 开局指南卡按属性面板画（11-07）：实机截图，在 GCP（tools/gcp_render.py --job custo… | 2026-11-07 |
| `probes/package_specter_doll_idle.py` | 归溟幽灵鲨替身待机 native_doll_idle 改按 6 fps 采样（10-21 用户实测「替身抽搐」）。 | 2026-10-21 |
| `probes/phone_cards_1109.py` | 手机三选一 + 精英化演出截图（11-09）：桌面 1280×720 / 手机横屏 844×390@2 / 956×440@2（含灵动岛 +… | 2026-11-09 |
| `probes/portrait_all_shots.py` | 选人 / 图鉴舞台立绘全员截图 + 拼图（10-21 水月立绘大小 / 脚底线核对）。 | 2026-10-21 |
| `probes/recruit_freq.py` | 招募 / 换人出现频率统计（10-26 用户「后期换干员的频率高吗」）：读 balance_run 的原始 JSON（build/balan… | 2026-10-26 |
| `probes/review_eyja_volcanic_weight.py` | Build faithful before/after review media from actual viewport PNGs. | 2026-10-20 |
| `probes/review_siege_ulpianus.py` | Assemble actual Godot viewport captures; never overlay character art o… | 2026-10-20 |
| `probes/review_skalter_specter.py` | 浊心斯卡蒂 / 归溟幽灵鲨候选审阅图：每槽常速 GIF、4 倍慢放 GIF、8 倍逐帧（带网格与原点）、新旧对照总览。 | 2026-10-21 |
| `probes/review_ulpianus_impact.py` | Compare saved real viewport frames, without repainting or overlaying e… | 2026-10-20 |
| `probes/roster_card_shots.py` | 图鉴格子 / 选人名册卡截图（10-21 小人居中、统一缩放的改前改后对照）。 | 2026-10-21 |
| `probes/settings_shots.py` | 设置页三页截图（10-22 设置精简 16 行 + 画质四档）：桌面 1280×720、手机横屏 1480×720（--touch），窗口在… | 2026-10-22 |
| `probes/settle_bgm_rec.py` | 结算配乐录像（10-28 用户「结算的 BGM 还是老的主题曲，换成新的主题曲」）：胜利结算 + 失败（倒下过渡 → 结算）各一段，带声音的… | 2026-10-28 |
| `probes/share_photo_rec.py` | 分享卡拍照式出场的录像（10-28 用户「分享卡出来的动效能不能跟拍照一样」）：tests/settlement_btn_rec --sha… | 2026-10-28 |
| `probes/shop_layout_1108.py` | 商人页版式截图（11-08 用户「商人界面要不要也让商人露个脸」）：桌面 1280×720 / 手机横屏 844×390@2 / 956×4… | 2026-11-08 |
| `probes/synergy_capture.py` | 旧的隐藏连携（docs/160）的演示录像。那套系统和配套场景 `synergy_capture` 12-30 删了，要从历史里取 | 2026-10-26 |
| `probes/ta_fx_review.py` | 特效 TA 审阅取证（docs/127 §6）：art/incoming/fx_*.png 全量量化（只读资源）。 | 2026-10-23 |
| `probes/ta_review_sheets.py` | TA 审阅取证（docs/127）：从 art/incoming 帧条直接拼对照图 + 量化指标（只读资源）。 | 2026-11-18 |
| `probes/title_ref_mock.py` | 主界面视觉方案样图（docs/125 §7，10-22 用户参照图 build/ui_ref/title_ref_1022.png：像素夜海… | 2026-10-22 |
| `probes/ui_unify_1105.py` | 局内其余界面按指挥台统一（用户 11-05「指挥圆盘也可以改成 prts 风格…剩下的你也都一起做一下」；卡片 / 商店不改、结算不改）。只… | 2026-11-05 |
| `probes/wheel_style_shots.py` | 指挥圆盘终末地风格截图 / 动效录像（docs/144）。走 tools/godot_runner（并发上限、窗口放副屏 / 屏幕外、静音）。 | 2026-10-24 |
| `promo/gen_v2.py` | PV v2（11-08 晚，参考官方水月 PV 剪法重剪）：按小节写镜头表 → edit.json 的 main2 / vert2 + mu… | 2026-11-08 |
| `promo/pv3d_blender.py` | PV 3D 开头 · Blender 版（11-08）：海水中（不要海床），学官方水月 PV 的渲染感——深海军蓝压底、头顶水面光 + 光束、 | 2026-11-08 |
| `promo/pv3d_run.py` | 跑 pv3d.gd 出 3D 开头（本机 1 个 Godot，Forward+），帧编成 mp4 后删帧。 | 2026-11-08 |
| `promo_cover_1107.py` | 商店封面 11-07 重做（itch 630×500 / B站 Toy 1200×900 4:3）：只用游戏内像素资产 + 实机截图。 | 2026-11-06 |
| `promo_cover_regrade.py` | 商店封面 11-07（用户：在 Toy 那版基础上只调色）：art/promo/toy/toy_poster_shadow_1014_4x3… | 2026-11-06 |
| `promo_doctor_point.py` | 封面用：博士待机第 0 帧加一条向前（右）伸出、食指指向前方的手臂（游戏里没有这个动作，只给封面用）。 | 2026-11-06 |
| `pxplane_beam_lumen.py` | 流明「灯塔守望」光束重做（docs/255 §6，11-05 用户「流明那个光束得重新做一下」）的出图：只拍这一招。 | 2026-11-05 |
| `pxplane_gif_exusiai_ult.py` | 能天使终结技转平面（docs/262 §11，ult/px_plane；口径 Claude outputs/pxplane_briefs/u… | 2026-11-18 |
| `pxplane_gif_gladiia.py` | 歌蕾蒂娅转平面的送审 GIF（docs/263；协调人 11-05 新流程：上 GCP 前先给用户看 GIF，只用 Python、不开 Go… | 2026-11-05 |
| `pxplane_gif_mizuki.py` | 水月转平面（docs/261）交审前预览：只用 Python 把烘焙好的帧条（game/art/fx/pxp/pxp_mz_*.png + … | 2026-11-05 |
| `pxplane_gif_specter.py` | 归溟幽灵鲨转平面（docs/268）交审前预览：只用 Python 把帧条（game/art/fx/pxp/pxp_su_*.png + d… | 2026-11-05 |
| `pxplane_kal_preview.py` | 凯尔希转平面实机预览（docs/265；协调人 11-05：上 GCP 出一组图鉴演示截图，只出各招 E2，不出录像、不跑 TRACE，看实… | 2026-11-05 |
| `pxplane_lateglow.py` | 后期混战刺眼度（docs/274 §2.4，GCP 上跑，本机不开 Godot）：同种子同一局 8:00 起 secs 秒，跑两遍 | 2026-11-05 |
| `pxplane_refcol.py` | 转平面三栏对比前面补「原作」一栏（docs/256 §4：原作参照图只在本机，不上 GCP、不进 git）。只用 Python，不开 God… | 2026-11-05 |
| `pxplane_shots_irene.py` | 【艾丽妮分支版（docs/272，11-05）：由 pxplane_shots_saria.py 复制，加艾丽妮一项与连携「提灯一照」事件】… | 2026-11-05 |
| `pxplane_shots_lappland.py` | 【拉普兰德版（docs/273），照塞雷娅版另存：没有「旧做法原样贴」对照、连携事件认 ll_link】转平面试验（docs/246 斯卡蒂… | 2026-11-05 |
| `pxplane_shots_suzuran.py` | 【铃兰分支版（docs/271，由塞雷娅版另存）】转平面试验（docs/246 斯卡蒂、docs/254 星熊；fx/px_plane）的看… | 2026-11-05 |
| `pxplane_shots_wisadel.py` | 【维什戴尔分支版（docs/274），从 pxplane_shots_saria.py 复制，加 wisadel】转平面试验（docs/24… | 2026-11-05 |
| `pxplane_ult_gif_skadi.py` | 斯卡蒂终结技转平面预览（docs/246 §16，本机不开 Godot）：pixelfx 直接出 up / gd 两层帧条，按游戏的层次拼成… | 2026-11-05 |
| `pxplane_waterwhale_ulpianus.py` | 乌尔比安 S3「纯水做的鲸」程序生成试样（docs/266 §13 B 路线，用户 11-05「纯水做的鲸鱼，而不是鲸鱼套着一层水」）。 | 2026-11-05 |
| `relic_icons_hand_a.py` | 手摆藏品图标 · 第 A 批（入口 tools/relic_icons_hand.py 会调用 register(icon)）。 | 2026-10-11 |
| `relic_icons_hand_b.py` | 手摆藏品图标 · 第 B 批（入口 tools/relic_icons_hand.py 会调用 register(icon)）。 | 2026-10-11 |
| `relic_icons_hand_c.py` | 手摆藏品图标 · 第 C 批（入口 tools/relic_icons_hand.py 会调用 register(icon)）。 | 2026-10-11 |
| `relic_icons_hand_d.py` | 手摆藏品图标 · 第 D 批：职业系列余下 20 张（底图 + 右下角变体小标，见 relic_icons_hand_c.py）。 | 2026-10-11 |
| `relic_icons_hand_e.py` | 手摆藏品图标 · 第 E 批（入口 tools/relic_icons_hand.py 会调用 register(icon)）。 | 2026-10-11 |
| `relic_icons_hand_f.py` | 手摆藏品图标 · 第 F 批（入口 tools/relic_icons_hand.py 会调用 register(icon)）。 | 2026-10-11 |
| `relic_icons_hand_g.py` | 手摆藏品图标 · 第 G 批（入口 tools/relic_icons_hand.py 会调用 register(icon)）。 | 2026-10-11 |
| `relic_icons_hand_h.py` | 手摆藏品图标 · 第 H 批（入口 tools/relic_icons_hand.py 会调用 register(icon)）。 | 2026-10-12 |
| `sami_icebug_fx_mock.py` | 冰爆源石虫死亡冰爆 · 两个方向样张（不实装，11-25 用户嫌「不像冰爆」）。 | 2026-11-25 |
| `sami_slashpix_gen.py` | 利刃刀光像素帧条（协调人 11-30：刀光要像素手绘多帧斩击，按精灵像素尺度、硬边、有限调色板，不是几何月牙） | 2026-11-30 |
| `sfx_event_log.py` | 跑一局记下每个音效播放请求（sfx.gd --sfxlog），给本机离线混音对照新旧音效用（docs/255 §7，流明攻击音效）。 | 2026-11-05 |
| `sfx_offline_mix.py` | 离线混音：把 tools/sfx_event_log.py 记下的同一局音效事件表，按「改前 / 改后」两套规则混成音频（docs/255 … | 2026-11-05 |
| `solo_carry_batch.py` | 单人局胜率批跑（docs/252）：20 名干员各当一次队长 × 种子 × 潮位，机器人 normal，两组对照： | 2026-11-04 |
| `suno_layers_demo.py` | Suno 整首分层配乐演示（docs/164）：按 sfx.gd 同一套调度（小节线切层 / 战斗换段等小节线 / 淡入淡出速率 / vol… | 2026-10-27 |
| `suzuran_atk_rec.py` | 铃兰普攻音效候选录像（11-16）：铃兰当队长、机器人打一段，原速原色 30 帧录 10 秒（游戏钟与录像钟 1:1）。 | 2026-11-16 |
| `sword_wave_styles_rec.py` | 藏品剑气按武器分类的对照录像（用户 10-27，docs/170 §7）：同一场景、同 seed，德克萨斯 / 推进之王 / 艾丽妮 / 乌… | 2026-10-27 |
| `test_art_lint_rect.py` | （没写） | 2026-10-20 |
| `test_beam_audio.py` | Spectral and loudness guard for the shared Boss beam cues. Run without… | 2026-10-27 |
| `test_enemy_art_check.py` | （没写） | 2026-10-18 |
| `test_web_pxp_pack.py` | Verify actual battle FX keep the same visible texels after Web atlas p… | 2026-11-10 |
| `texas_s3_ab_gif.py` | 德克萨斯 S3 方案 A / B 示意 GIF（11-06 用户「S3 要不然设置成攻击一次回一次原地呢，会不会显得没那么奇怪」）：只用 P… | 2026-11-06 |
| `texas_s3_slash_gif.py` | 德克萨斯 S3 示意 GIF（11-06 用户「S3 每一次斩击可以是更加明显的一道斩击」「不要太粗，但是要亮」「给我看 gif 就行，不用… | 2026-11-06 |
| `tier_ramp_solve.py` | 普通怪单下伤害：换档渐入 + 显式折扣曲线（docs/335 §7）。静态复算，模型同 tools/balance_audit_1110.p… | 2026-11-12 |
| `ulp_feel_rec.py` | 乌尔比安手感对照录像（10-28 用户「乌尔比安的手感不太好，钝感很强」）：乌尔比安当队长、高手机器人自动走位，原速 30 帧（--real… | 2026-10-29 |
| `ult_dmg_audit.py` | 终结技伤害现状（docs/302）：读 cloud-results/<分支> 里 balance_run 的原始 json（批跑带 --ul… | 2026-11-07 |
| `ult_dmg_pair.py` | 终结技伤害配对（docs/302）：按（编队, seed, 安慰剂）配对两组 cloud-results，出每档胜率、各份实现胜率、负转胜 … | 2026-11-07 |
| `ult_eyja_mock.py` | 艾雅法拉终结技「海底火山」转平面版的本机样稿（docs/259 §7）：只用 Python + 本机 pixelfx 库出帧条，按原终结技的… | 2026-11-05 |
| `ult_px_hoshiguma_art.py` | 星熊终结技「般若反震」转平面画面（docs/254 §8，开关 ult/px_plane）的像素图形（Python 版，送审 GIF 用；点… | 2026-11-05 |
| `ult_px_hoshiguma_gif.py` | 星熊终结技「般若反震」转平面送审稿（docs/254 §8，ult/px_plane）：只用 Python、不开 Godot。画法读 too… | 2026-11-05 |
| `ult_px_logos_art.py` | 逻各斯终结技「句点」转平面画面（docs/258 §9，开关 ult/px_plane）：像素图形 Python 版 + 送审 GIF。只用… | 2026-11-05 |
| `ult_px_lumen_gif.py` | 流明终结技 Q「灯火不灭 · 灯塔」转平面送审（docs/255 §9，ult/px_plane）：只用 Python、不开 Godot。 | 2026-11-06 |
| `ult_px_lumen_gif2.py` | 流明终结技 Q「灯塔」送审第二版（ult_brief.md 第 9 条，11-05 晚）：以原版为底，配色对齐普攻 / 技能定稿，只往上叠。… | 2026-11-06 |
| `ult_px_mizuki_av.py` | 水月终结技转平面送审（docs/261 §8）：并排对照 + 带音效的新版视频，只用 Python + ffmpeg，不开 Godot。 | 2026-11-05 |
| `ult_px_texas_art.py` | 德克萨斯终结技 Q 转平面画面（docs/257 §8，开关 ult/px_plane）的像素图形（Python 版，送审 GIF 用；接进… | 2026-11-05 |
| `ult_px_texas_gif.py` | 德克萨斯终结技 Q 转平面画面（docs/257 §8，ult/px_plane）送审 GIF：只用 Python、不开 Godot。 | 2026-11-05 |
| `ult_rework_ab.py` | 终结技重新定位 A/B 汇总（docs/250）：开关 ult/rework 与各旋钮、加上 growth/late_shape 的多组对比… | 2026-11-04 |
| `ult_wd_recolor_gif.py` | 维什戴尔终结技「只改颜色」送审 GIF（docs/274 §8）：左原版 / 右 ult/px_plane_wisadel = 1，只用 P… | 2026-11-06 |
| `warn_v2_capture.py` | Capture real late-game warnings through the shared silent/off-screen r…（配套场景 `warn_v2_probe` 12-30 删了，要从历史里取） | 2026-11-04 |
| `warn_v2_metrics.py` | docs/221 mask method, on frozen real frames; not a gameplay TRACE chec… | 2026-11-04 |
| `wd_echo_ab.sh` | 维什戴尔余响收缩环新旧同帧对照，云机上跑（原在 `tools/gcp/render_jobs/`）。旧画法 12-30 删了，要比得拿两个提交 | 2026-11-08 |
| `wd_fog_rec.py` | 维什戴尔红色体积雾送审录像（11-06，fx/wd_fog_v / fx/wd_smoke）：图鉴演示（tests/elite_demo_s… | 2026-11-06 |
| `wd_proto_perf.py` | 维什戴尔终结技原型帧时对照（docs/353）：同种子同局，ult/wd_proto 各档 × 画质档各跑一局（桌面窗口放屏幕外、静音）， | 2026-11-17 |
| `windup_rec.py` | 普通怪蓄力改前 / 改后录像（docs/182）：开窗口局（走 godot_runner：屏外、静音、全机并发上限），同 seed 同时段各… | 2026-10-28 |
| `wisadel_calm_rec.py` | 维什戴尔收特效新旧对照录像 + 每秒新生成数统计（docs/220）。旧写法 12-30 删了，要比得拿两个提交 | 2026-11-02 |

## 测试和截图场景（48 个）

| 文件 | 干什么的 | 最后改动 |
|---|---|---|
| `tests/attack_timing_capture.gd` | （没写） | 2026-10-18 |
| `tests/beacon_hint_rec.gd` | 引航灯标提醒录帧（10-28 用户「灯塔还没被激活时加提醒」；不进快检）：开窗口、--fixed-fps 30 逐帧存 rec_<帧>.pn… | 2026-10-28 |
| `tests/bgm_memory_test.gd` | Export with Sfx + this scene and tools/web/engine_patch.py; run silent… | 2026-10-28 |
| `tests/clarity_text_test.gd` | （没写） | 2026-11-04 |
| `tests/demo_hitch_probe.gd` | 演示首点耗时探针（10-21）：模拟标题页预热完成后，在 SubViewport 里建演示局（同 gallery._demo_start）， | 2026-10-21 |
| `tests/doll_flash_capture.gd` | 归溟替身闪现录像（10-21 法术脉冲版）：队长归溟、精二，右侧刷一团木桩怪，第 10 帧直接触发一次替身闪现，逐帧截图并打印替身位置。 | 2026-11-25 |
| `tests/elite_squad_capture.gd` | 静默录帧夹具（docs/161）：紧急作战精英小队（endings._spawn_elites）从画面边缘压上来：红色描边 + 共用词缀。 | 2026-10-26 |
| `tests/enemy_identity_capture.gd` | Silent rendering fixture for armor indicators and the existing aura. | 2026-10-18 |
| `tests/entry_capture.gd` | 入场条录像（10-22，原作 Start 轨）：开场编队落地 → 第 130 帧局中招募 → 第 175 帧换人，逐帧截图。 | 2026-10-22 |
| `tests/event_cg_shots.gd` | docs/156 事件插画接入自审：依次打开 6 件事件的面板各截一张（build/<--shots-out>/e_<id>.png）， | 2026-10-29 |
| `tests/event_gallery_shots.gd` | 图鉴「事件」页截图（docs/184 §11）：填一份示例记录（不存盘），打开图鉴切到事件页， | 2026-10-30 |
| `tests/final_break_preview.gd` | 四只最终 Boss 各进一次破绽的录像（用户 10-28「最终 Boss 的破绽字都不要」）：走公共 combat.start_break， | 2026-10-28 |
| `tests/follow_pause_capture.gd` | 队友跟随停顿候选录像（10-21，character.gd _follow_paused）：队长按固定节奏连续冲刺，逐帧截图。 | 2026-10-21 |
| `tests/founder_layer_capture.gd` | 静默截图夹具（docs/145 §5）：深溟奠基者踏地结算瞬间——地裂、冲击环、预警轮廓应画在队长 / 怪物之下。 | 2026-10-24 |
| `tests/grains_bench.gd` | 颗粒模板微基准（docs/50 §26，帧率会话 10-25）：同一窗口里几份 fx_grains 轮流跑满预算，量 step 与 _dra… | 2026-10-25 |
| `tests/headhunt_professions_preview.gd` | （没写） | 2026-10-25 |
| `tests/headhunt_shots.gd` | 寻访各屏截图 + 滚动 / 不出框检查（10-25）：入口 / 选职业 / 指定干员（含滚动后）/ 揭示 / 本次寻访。 | 2026-10-26 |
| `tests/horde_depart_capture.gd` | 静默录帧夹具（docs/158）：一圈大群按「慢慢来」分批出发（spawner._horde_loose），看后几批会不会一直站在原地。 | 2026-10-26 |
| `tests/hud_ult_rec.gd` | 终结技并进左上（ui/hud_ult_v）+ 连携提示（ui/link_cue）原型的截图与录帧（10-30；不进快检）： | 2026-10-30 |
| `tests/ishar_window_probe.gd` | 伊莎玛拉输出窗口探针（docs/170 §8）：三幕各 60 秒正式 AI 自然流程（不强制起手），玩家无敌、贴着 Boss 130px 绕… | 2026-10-27 |
| `tests/lamp_mire_capture.gd` | 静默录帧夹具（docs/147）：灯火与溟痕。前半段灯火 100（身边溟痕慢慢褪去），后半段灯火 12（附近溟痕朝队长蔓延）。 | 2026-10-25 |
| `tests/loading_shot.gd` | 进局载入页截图（11-07 像素海面改版验收）：把 screens/loading_screen.gd 放进 SubViewport，按 -… | 2026-11-06 |
| `tests/logos_projectile_capture.gd` | （没写） | 2026-11-25 |
| `tests/madness_flow_shots.gd` | 10-29 用户卡死复现：路口一翻开狂徒妄念 → 选项 → 面板是否正常（窗口模式，走真实翻面计时器）。截图到 build/madness_… | 2026-10-29 |
| `tests/merchant_leave_capture.gd` | 商人「即将离开」指示截图（10-22b：横幅取消后靠屏边指示金红快闪 + 剩余时间红弧表现）：商人放在屏外与屏内各截几帧。 | 2026-10-23 |
| `tests/mimic_moves_capture.gd` | 静默录帧夹具（docs/145 §4）：图鉴演示里的箱形恐鱼——现形尖叫（光环随它移动、期间不咬）→ 连咬两口。 | 2026-10-25 |
| `tests/mire_trail_capture.gd` | 静默录帧夹具（docs/155）：4 只狂暴的深溟引痕者追着绕圈走的队长 60 秒，看拖痕溟痕怎么长、会不会顶满上限后停住。 | 2026-10-26 |
| `tests/node_cards_shots.gd` | docs/154 翻卡界面截图（自审用）：首通后、已达成结局二 / 三 / 四（入口卡描色边）的一局，直接发路口一的牌， | 2026-10-26 |
| `tests/op_ui_capture.gd` | 界面立绘验收截图（10-23 用户：招募卡三张大小统一；选人 / 图鉴用 @2x 精细版，不进快检）： | 2026-10-23 |
| `tests/paranoia_hold_preview.gd` | 偏执泡影卡点泡膜硬化录像（10-28 防速杀，docs/170 §3w）：一阶段、二阶段各停在刻度上 4 秒，看硬化多面壳 + 剩余时间弧。 | 2026-10-29 |
| `tests/perf_context_test.gd` | 独立无头运行：--script res://tests/perf_context_test.gd | 2026-11-10 |
| `tests/recruit_intro_capture.gd` | 招募卡长简介截图验收（10-30 用户写定的 20 句 gallery.intro；不进快检）： | 2026-10-30 |
| `tests/recruit_offer_capture.gd` | 入队邀请二选一截图（docs/252 验收用，不进快检）：铜印 / 银印 / 事件三种来源各存一张 PNG，另存一张键盘焦点在「婉拒」上的。 | 2026-11-04 |
| `tests/response_demo_capture.gd` | 响应动作示范录屏（docs/118）：开窗口跑，逐帧截图到 build/response_demo/<demo>/，再由脚本拼成 gif。 | 2026-10-29 |
| `tests/retreat_capture.gd` | 共用撤退表现录像（10-21，squad.remove 撤退表现）：开局编队 → 第 20 帧换下一名队友（离队撤退）→ 第 70 帧队长倒… | 2026-11-06 |
| `tests/run_journey_test.gd` | godot --headless --path game res://tests/run_journey_test.tscn -- --re… | 2026-11-10 |
| `tests/settle_motion_rec.gd` | 结算入场动效录帧（docs/62 §3.21b，10-28 用户「结算的动效再重新设计一下，出现的太快了」；不进快检）：开窗口、--fixe… | 2026-10-28 |
| `tests/skalter_domain_rec.gd` | 浊心斯卡蒂领域录帧（10-29 用户「领域换色 + 粒子表现、去刀光、歌声命中」；不进快检）：开窗口、--fixed-fps 30 逐帧存 … | 2026-10-29 |
| `tests/specter_s2_rec.gd` | 归溟幽灵鲨二技能「操作替身」录帧（10-29 用户「二技能改成操作替身」；不进快检）：开窗口、--fixed-fps 30 逐帧存 rec_… | 2026-10-29 |
| `tests/sprite_batch_bench.gd` | 敌人绘制写法微基准（docs/50 §31，调研报告 build/perf_tech_survey.md 第 1 项「GDScript 版 … | 2026-10-26 |
| `tests/tenpull_summary_shot.gd` | 十连总览截图（10-26 设计自审）：--roster=new 下做一次新手十连，直接切到十人总览，等 3 秒截 shot_tenpull_… | 2026-10-26 |
| `tests/three_lifecycle_trace.gd` | Deterministic effect trace: both revisions run this same harness. | 2026-10-18 |
| `tests/three_operator_art_capture.gd` | （没写） | 2026-10-19 |
| `tests/touch_zone_probe.gd` | 触屏判定区探针（docs/349，11-16 安卓 B站真机参数）：按 --touch --safe=… --capsule=… 的窗口，在… | 2026-11-16 |
| `tests/trail_shot.gd` | 跑动拖尾代表色对照截图（docs/146；不进快检）：逐个干员当队长，按住 D 向右跑 80 帧，截主控附近一块（每人一张）。 | 2026-11-01 |
| `tests/warn_v2_shapes.gd` | Controlled fixture using production warning draws; not a simulated lat… | 2026-11-04 |
| `tests/wisadel_phase_trace.gd` | （没写） | 2026-10-18 |
| `tests/wisadel_s2_capture.gd` | （没写） | 2026-10-24 |
