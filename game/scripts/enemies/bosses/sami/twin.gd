## 哈兰杜汗（khan）与路加萨尔古斯（lion）（结局四 终始，双 Boss）：docs/393 §13 重写（用户 11-25 重点）+ §11.8 招式 + §12.4 威慑下限。
## 整只的读法：鞭、刻度、沙、两支军队。阶段按两王合计生命：
##   一幕「对峙」（>66%）：轮流单打。主攻王追人出整套招，牵制王退回自己的营地（西 = 哈兰、东 = 路加）只放小件；
##       主攻 9 秒后蓄大招（征服 / 敕令，r240，拖圈 2.1 + 锁定 2.5 = 4.6 秒），牵制王起身走来接手 = 借刀；砸完换手。
##   二幕「分兵」（66–33%）：两王都上场，哈兰压近、路加控场（离队长 300–420）；合击「影下冲阵」「沙漏鞭笞」；每 15 秒双大招互瞄对方。
##   三幕「两军」（<33%）：流沙河；新合招「对决」（每 12 秒，两王相向冲锋 460、撞后沙浪、后仰 1.5 秒，受伤总倍率约 ×1.82；交汇点在大招圈里时 3.5 秒，见 _duel）。
##       （12-03 §16.7 开幕「两军」对冲已删，只留开场延时；12-22 第三步补充改正注释）
##   决胜：一王倒下 → 3 秒定格演出（剩下那位无敌、停手、致意），之后移速 100、冷却 ×0.6、受伤 × decisive.taken（现 1.0；12-22 docs/448 D1 改正注释，原写 ×0.7），大招改瞄队长；终局大招每 15 秒（4.5 秒蓄力、r440）；
##       倒下那位跪在原地，剩下那位的弹绕开他（r60）。
##       旋钮 boss/twin_form 开着：定格 3 秒里剩下那位把坐骑叫来骑上去，招式多打一下（见 _form）。
## 主轴「借刀」（docs/392 §15.4 A）：大招圈先画在队长身上，以 130 px/秒追队长 2.1 秒（DRAG_SPD，比走路 180 慢 = 150 × squad/leader_speed_mult 1.2），落定前 2.5 秒锁定（用户 12-22 定，原 0.7：不冲刺走不出去）——把圈牵到另一个王身上再走出去；
##   砸中另一个王：晕眩 4 秒（STUN_T）、窗口里总受伤 ×1.54（WINDOW，已含破绽 break_mult）；两王平时受伤 ×0.44（GUARD，「王者护卫」）。用户 12-22 定：照意志把两档收到 3–4 倍（取 3.5；绝对值按用时不变取，按占时加权的平均 0.66 → 0.63），原 ×3.0 / ×0.2 差 15 倍（docs/393 §20.4）。三个都可用 boss/twin_stun / twin_window / twin_guard 调。
## 配乐钩子（音频接，docs/393 §13.7）：_music("swap", 主攻王) / ("both") / ("fall") / ("decisive", 胜者) / ("end")；有 g.music.twin_event 就调，否则写 g 的 meta twin_music。
## 画面全部占位（营地、随从、沙河、门扉都只画简单图形），正式特效交 fx-declutter。
extends "res://scripts/enemies/bosses/sami/sami_boss.gd"

const CAMP_DX := 380.0
const ULT_R := 240.0
const ULT_DUR := 2.8       # 双大招互瞄（mate）：圈跟着王走、不追队长，从圈心走出去要 (240 + 12) ÷ 105 + 0.1 = 2.5 ≤ 2.8
const ULT_LOCK := 0.7
## 拖圈（drag）= 追队长 DRAG_T 秒 → 锁定 DRAG_LOCK 秒 → 落下。用户 12-22 定：改回走路能躲开。圈一直贴着队长，锁定那一刻最坏就站在圈心，
## 所以锁定段自己要够从圈心直线走出去：359 §2.3 (240 + 12) ÷ 105 + 0.1 = 2.5 秒（原 0.7 秒，按走路 180 也只走 126 px，不冲刺出不去）。
## 拖动 130 < 走路 180，追踪段 2.1 秒不变（够把圈拖到另一个王身上）；总长 2.8 → 4.6 秒（原作征服 / 敕令都蓄力 5 秒）。快检 twin_down 逐帧走一遍
const DRAG_T := 2.1
const DRAG_LOCK := 2.5
const DRAG_DUR := DRAG_T + DRAG_LOCK
const DRAG_SPD := 130.0   # 11-26 测试台：90 时 2 秒多只能拖 190，够不到牵制王
const STUN_T := 4.0
const GUARD := 0.44        # 平时受伤（王者护卫）；用户 12-22 定比例收到 3–4 倍（取 3.5），取值办法见 docs/393 §20.4（11-26 起是 0.2 / 3.0）
const WINDOW := 1.54       # 被砸中窗口的总受伤倍率
const BLINK_LEN := 450.0   # 瞬身（12-22：400 → 450，§14.10 / 359 §2.6 爆发位移下限 450）
const TIP_LEN := 640.0     # 鞭梢（12-22：620 → 640，359 §2.6 射程 ≥640）
const DUEL_LEAN := 1.5     # 对决撞完后仰
const DUEL_LEAN_ULT := 3.5 # 交汇点落在征服 / 敕令圈里时（§13.4 借刀加成）
const CLASH := {"khan": [77.0, 148.0], "lion": [94.0, 168.0]}   # 对冲（换形态开着时，docs/448 §10.12）：两把兵器交上时离交汇点多远（只画）、被震退到多远（真实位置）；路加的剑长，站得远些
const DUEL_TILT := PI / 12.0   # 换形态开着时对决的冲锋线最多斜这么多：两位的动作都是侧身，竖着冲就成了平移，起手式也落在屏幕外
const DUEL_VIEW := 410.0      # 同上，站位离队长横着最多这么远：手机、平板上也看得全
const BG_QUIET := 1.5      # §19 #3 背景弹让路的余量


## ---- 每招对应的原作动作（docs/448 §9.3；用户 12-23：「冲锋的时候可汗是不是也得有对应的起手式指挥动作？这种细节也得注意，在所有的boss设计里面」）
## 旋钮 boss/twin_pose 缺省 0 = 全部共用攻击条（现状）；冲阵 / 天途的举刀发令跟着骑兵样张（boss/khan_cavalry）一起开。只换画面，判定和时刻不动。
##   哈兰：attack 转身横斩（鞭扫、战意鞭笞、支援）；command 举刀 → 挥平指前（冲阵、天途、纵马、对决、鞭梢、开场对撞）；conquer 征服三段
##   路加：command 举剑 → 指前（王令、对决、开场对撞）；cast 举手握拳（历盘、沙漏、逆历、万历、支援）；edict 敕令三段；blink_out / blink_in 瞬身


func _acts() -> bool:
	return Bal.v("boss/twin_pose", 0.0) > 0.0


func _act(nm: String) -> String:
	return nm if _acts() else ""


## 画面照原作改（docs/448 §10.8，旋钮 boss/twin_canon，缺省 0 = 现状）：画法在 themes/sami/mech/twin_canon.gd，这里只管弹的颜色 / 弹形、招名和报时机。
## 预警、时长、伤害都不动；唯一碰到判定的是历盘的弹收一档（判定半径 13 → 10）
func _canon() -> bool:
	return Bal.v("boss/twin_canon", 0.0) > 0.0


## ---- 一幕比一幕难 + 决胜换形态（docs/448 §10.10；用户 12-25「击败任意一个之后，另外一个变得更难，形态也改」「接着改成一幕比一幕难」）
## 旋钮 boss/twin_form 缺省 0 = 现状。要和 twin_pose、twin_canon 一起开：新形态整套都是动作帧条，招式画法都是照原作那版。
##   决胜：剩下那位把坐骑叫来骑上去（官方图：可汗骑黑鳞甲红毛马冲锋、路加骑狮举剑），每招都多打一下：
##         血不补，倒下时剩多少就是多少（用户 12-26）；骑着受伤 ×0.44（FORM_TAKEN，用户 12-26）；前蹄落地那一下，脚下的火炭 / 沙往外滚两拨（_land_spill）；
##         哈兰天途整队冲过去、拨马再冲回来（五骑跑过的线上都留火炭），鞭扫正手接反手，鞭梢连抽两下，纵马更勤；
##         另外把三幕的可汗冲阵带过来（余波几乎不断，只等终局大招那一大批散掉，不然永远轮不到，见 _ride_busy）；
##         路加瞬身连扑两次、头一次两只友伴夹着扑，历盘放完整盘倒着走回来，另外把王令带过来、加到三只；
##         冲过、扑过的那条线上还留着火炭 / 沙，躺一会儿再往前滚；终局大招蓄力时火 / 沙从圈心往外漫，落下后再从圈沿往圆心塌。原作「决胜」：一方退场，另一方攻速、移速都 +100%，大招改砸我方
##   一幕：牵制王的小件减量、背景弹减半；三幕：二幕那两样合招接着来，一位蓄拖圈大招时另一位接着出招，瞬身、逆历、对决补余波。单发伤害都不动
##   余波颗数按段乘 FORM_SPILL（用户 12-22 的线：测试台均值 ≥80、峰值 ≥260），一绺、一撮各有封顶，多出来的铺到别的线上，不往一处堆
const FORM_SPILL := [1.9, 2.1, 2.2, 3.6]   # 一 / 二 / 三幕、决胜
const STRAND_MAX := 18     # 换形态开着：一绺火星最多几颗（再多就拖成一条长虫），一撮时砂最多几颗（再多就码成一块砖）
const HEAP_MAX := 12
const STAY_MAX := 2.6     # 换形态开着：余波都飞满这么久（§8.1 的上限，原来各招 1.8–2.5）。弹不加密，只是飞得远一点才散
const CALL_T := 0.95       # 定格演出：举兵器致意，这一刻挥下、坐骑从背后跑来
const UP_T := 1.95         # 坐骑到跟前，翻身上去；3 秒整前蹄落地 = 开打
const FORM_R := 36.0       # 骑着的受击半径（步行 28 / 26；四条腿跨约 120）。只管挨打；撞到队长还按步行的算（touch_r）：冲锋线半宽 30，按 36 算的话站在线外也会被蹭到
const FORM_TAKEN := 0.44   # 骑着的受伤倍率（boss/twin_form_taken）：和前三幕平时一样硬（同 GUARD）。用户 12-26 定「更耐打」：不补血以后，11-20 定的 0.7 决胜中位只剩 11 秒。原作「决胜」也是防御、法抗大涨。旋钮关着照旧用 enemies.json 的 decisive.taken（1.0，11-26 为缩短这一段改的）
const SWEEP_2ND := 0.1     # 鞭扫：正手扫完多久亮反手
const SWEEP_IN := 130.0    # 里圈那绺火星离他多远：坐骑半身宽 60，离外缘（260）那几绺也空得开
const TIP_2ND := 0.55      # 鞭梢两下隔多久
const SKY_2ND := 0.9       # 天途：第一趟冲出去多久后拨马回身（0.52 秒刹住，喘口气再起手）
const GAL_V := 1100.0      # 骑着冲的全速：和四骑亲随一样快，五骑一起到
const GAL_BR := 90.0       # 最后这么远才刹，前面一路不减速
const REIN_T := 0.24       # 刹住、收势那两格一共多久（charge_end 末两格）
const LEAP_2ND := 0.45     # 瞬身：落地多久后再扑
const LEAP_FLY := 0.12     # 骑着扑过去，画面上飞多久才落地（同 twin_ride.FLY；判定和位置照旧结算那一刻就到）
const BACK_AT := 3.0       # 历盘：起手多久后开始倒放（0.6 秒后弹转头；这时六层都放出来了，头一层还没到寿命）
const FREE_GAP := 0.8      # 三幕另一位蓄大招时自己出招，两招之间空多久
const PAIR_GAP := 11.0     # 三幕合招隔多久
const LINE_LIE := 1.0      # 冲过、扑过的线上那两撮先躺多久
const BREW_T := 0.8        # 终局大招起手多久后圈心开始往外漫（人已经跑开一段）
const BREW_GAP := 0.5      # 隔多久一批，一共 6 批；三幕的拖圈大招圈锁定后只漫 3 批
const KICK_T := 0.4        # 前蹄落地刨出来的弹，从蹄爪底下冲到该在的地方用多久
const KICK_2 := 0.18       # 两只前蹄一先一后落地，差多久
const DROP_2ND := [1.2, 1.9]   # 终局大招落下多久后第二拨往里塌（头一拨在圈沿放不下的那几簇）：[哈兰, 路加]。路加的沙漏停半拍才往里漏，腾地方慢
const ROOM := 180.0        # 倒下时剩下那位退到横着隔多远（对决撞完两位常常叠在一起）
const BREW_V := 95.0       # 往外漫多快：人走 180，往外跑的追不上
const MATE_HALF := 1.3     # 二幕双大招：红的、金的各占半圈，从正中往两边各这么宽（弧度）
const Art = preload("res://scripts/art.gd")
const PAIR_ROOM := 4.5     # 离下一次对决至少这么久才起合招


func _form() -> bool:
	return Bal.v("boss/twin_form", 0.0) > 0.0 and _acts() and _canon()


## 骑着（foot_tex = 步行那套帧条的名字，倒下时换回去）
func _riding(e: Dictionary) -> bool:
	return e.has("foot_tex")


## 被晕也把动作放完：眩晕不打断已经起手的招（预警、位移照走），身子先回了站姿就又成了立绘平移（同 BossPose.now 的口径）。
## 骑着时站定出招，动作放完再走：这些动作里坐骑的腿是站着的，边走边举就在地上滑。冲锋自己带位移，不管
func pose(e: Dictionary, rel: float, act := "", x := {}) -> void:
	super(e, rel, act, x)
	if _acts() and e.has("sfx_pose"):
		e.sfx_pose["st"] = true
	if not _riding(e) or act == "charge":
		return
	var ln: Dictionary = BossPose.line(str(e.tex) + "_" + (act if act != "" else "attack"))
	if ln.is_empty():
		return
	var h: Vector2 = ln.h
	var tail: float = float(ln.dur) - float(ln.at) - (h.y - h.x) + float(x.get("hold", h.y - h.x))   # 出手后还要多久才收完（算法同 BossPose.pick）
	e["plant_t"] = g.t + maxf(0.0, rel) + tail


## 打到第几段：0 / 1 / 2 = 一 / 二 / 三幕，3 = 决胜。只读，不像 _ctl 那样会新建；没有记录（余波自检里单独刷出来的）按二幕算
func _stage(e: Dictionary) -> int:
	if e.get("decisive", false):
		return 3
	var c = g.get_meta("twin_ctl") if g.has_meta("twin_ctl") else null
	return clampi(int(c.phase), 0, 2) if c is Dictionary and int(c.key) in [int(e.id), int(e.get("twin_id", -1))] else 1


## 测试台按幕记账用（boss_bench._act_row）：0 / 1 / 2 = 一 / 二 / 三幕，3 = 决胜，-1 = 头一位倒下的那 3 秒。e 先倒的话看另一位
func bench_act(e: Dictionary) -> int:
	var o = g.enemies_sys.by_id(int(e.get("twin_id", -1))) if e.dead else e
	if not o is Dictionary or o.dead:
		return -1
	if o.get("decisive", false):
		return 3
	return _stage(o) if mate_of(o) != null else -1


## most = 换形态开着时最多几颗（按幕乘完再封顶）
func spill_n(e: Dictionary, n: int, most := 9999) -> int:
	return mini(most, roundi(float(n) * spill_x(e) * float(FORM_SPILL[_stage(e)]))) if _form() else super(e, n)


func _stay(s: float) -> float:
	return STAY_MAX if _form() else s


func _khan(e: Dictionary) -> bool:
	return e.type == "khan"


func _nm(e: Dictionary) -> String:
	return "khan" if _khan(e) else "lion"


func mate_of(e: Dictionary):
	var want: String = str(D.ENEMIES[e.type].get("twin", ""))
	if e.has("twin_id"):
		var m = g.enemies_sys.by_id(int(e.twin_id))
		if m != null and not m.dead:
			return m
		return null
	for m in g.enemies:
		if not m.dead and m.type == want:
			e["twin_id"] = int(m.id)
			return m
	return null


## 两王共用的状态（存在 g 的 meta 上，按这场的哈兰 id 区分）
func _ctl(e: Dictionary) -> Dictionary:
	var key: int = int(e.id) if _khan(e) else int(e.get("twin_id", e.id))
	var c = g.get_meta("twin_ctl") if g.has_meta("twin_ctl") else null
	if not (c is Dictionary) or int(c.get("key", -1)) != key:
		c = {"key": key, "start": g.t, "attacker": "khan", "swap_t": g.t + 3.0 + 9.0, "phase": 0, "fall": {}, "combo_t": g.t + 6.0, "combo_i": 0,
			"double_t": 0.0, "duel_t": 0.0, "armies_done": false, "river": {}, "decisive_t": -1.0}
		g.set_meta("twin_ctl", c)
	return c


## 12-22 §19 #3 背景弹让路（docs/393 §19、docs/448 §3 / §6）：从现在起 secs 秒内（各招按「最后一段结算 + 1.5」预先算好），
## 两王的背景弹（哈兰沙粒、路加刻度）和牵制王的小件（支援）都暂停计时（12-22 第三步补充 P0：刻度 / 支援原来照样计时、这一圈不放）。
## 只给大招（征服 / 敕令 / 终局）、合招（影下冲阵 / 沙漏鞭笞 / 双大招 / 对决）和弹图案招（历盘 / 战意鞭笞 / 逆历）用（同 sami_boss.cast）；
## 鞭扫 / 鞭梢 / 瞬身 / 王令这类纯预警招不让。boss/twin_bg_quiet = 档位 k（同 sami_boss：1 全停、0.5 半速、0 只关让路，缺省 0）；
## 这里只写静场，计时按 k 后挪在 step（沙粒 / 刻度）和 _support（小件）里
func _quiet_both(e: Dictionary, secs: float) -> void:
	if not quiet_on(e):
		return
	var until: float = g.t + secs
	for k in [e, mate_of(e)]:   # 不写 var m = mate_of(e) 再下标：mate_of 没标返回类型，4.7 分析器把 m 推成 null，m["…"] 直接报 Parse Error
		if k is Dictionary:
			quiet_to(k, until)


func _music(ev: String, who := "") -> void:
	var mu = g.get("music")
	if mu != null and mu.has_method("twin_event"):
		mu.twin_event(ev, who)
	else:
		g.set_meta("twin_music", [ev, who, g.t])


func _camp(e: Dictionary) -> Vector2:
	return center(e) + Vector2(-CAMP_DX if _khan(e) else CAMP_DX, 0.0)


func _phase(e: Dictionary, m) -> int:
	var hp: float = maxf(0.0, float(e.hp))
	var mx: float = float(e.maxhp)
	if m != null:
		hp += maxf(0.0, float(m.hp))
		mx += float(m.maxhp)
	var f: float = hp / maxf(1.0, mx)
	return 0 if f > 0.66 else (1 if f > 0.33 else 2)


## 主攻 / 牵制 / 都上场 / 单打
func _role(e: Dictionary, c: Dictionary, m) -> String:
	if m == null:
		return "solo"
	if int(c.phase) == 0:
		return "attack" if str(c.attacker) == _nm(e) else "support"
	return "close" if _khan(e) else "field"


func step(e: Dictionary, dt: float, dir: Vector2, dist: float, ready: bool, _mate) -> void:
	tick(e, dt)
	if float(e.get("channel", 0.0)) > 0.0:
		# 12-22 第三步补充 B16：蓄力站定（channel，_start_ult / _final_ult 写）要逐帧递减（同 lead.gd）。原来只写不减：boss_ai 的 ready 恒假，
		# 每王放过第一次大招后 pick 再不出招（二重奏 / 二三幕招表实战不出），enemies 通用移动也一直停步（哈兰不再走近、决胜移速无效）
		e.channel = maxf(0.0, float(e.channel) - dt)
	if _canon():
		e["no_glow"] = true   # 不另点发光点：点位只按每条帧条的首帧取，身子一动就悬在外头（四成落空），每条第一次用还要扫一遍图
	if not e.get("decisive", false):
		e.cd_k = Bal.v("boss/cd_x_" + str(e.type), 1.0)   # 12-22 docs/448 D1：出招冷却倍率（缺省 1）；决胜时 _go_decisive 另乘 decisive.cd_k
	var quiet: bool = quiet_now(e)   # 12-22 §19 #3：任一王放大招 / 合招 / 弹图案招时两王的背景弹都让路（_quiet_both）
	var qk: float = q_k(e)   # 二次复核：静场里背景弹计时的暂停比例（档位 k：1 全停，0.5 半速）
	var sup: float = 0.5 if _form() and _stage(e) == 0 and str(e.get("role", "")) == "support" else 1.0   # 一幕收一点：牵制那位的背景弹减半
	if _khan(e):
		var adt: float = dt * (1.6 if _riding(e) else sup)   # 骑着：沙粒加快，和路加决胜时的刻度一样（3.2 → 2.0 秒）
		if not quiet:
			ambient(e, adt, "sand")   # 让路时沙粒计时也停（同冻僵 / 无敌）
		elif qk < 1.0:
			ambient(e, adt * (1.0 - qk), "sand")   # 半档：静场里沙粒按 1 − k 的速度计时
	elif not e.get("coma", false) and not e.get("invuln", false):
		if quiet:
			e["tick_t"] = float(e.get("tick_t", 0.0)) + dt * qk   # 12-22 第三步补充 P0：让路时刻度也暂停计时（原来照样计时、这一圈不放，叠上大招门长期比沙粒少约 13%）；二次复核按 k 后挪
		if sup < 1.0:
			e["tick_t"] = float(e.get("tick_t", 0.0)) + dt * (1.0 - sup)
		if (not quiet or qk < 1.0) and not e.has("ult") and g.t >= float(e.get("tick_t", 0.0)):
			# 11-30 结局密度（docs/393 §15.11）：路加的「刻度」压力层，以自己为心放慢刻度（70 px/秒，飞 5 秒），朝队长那格空着；单发 3%。原作「历法之王」。
			# 现行（12-03 / 12-07 改过）：每 3.2 秒（决胜 2.0）放 2 组 × 3 枚（_src / _cnt 可调）；原写每 1.6 秒（决胜 1.0）一圈 12 枚
			e.tick_t = g.t + (2.0 if e.get("decisive", false) else 3.2) / dens_k(e)   # 12-07 协调人审片（双王满屏又刺眼，总量减半）：1.6 / 1.0 → 3.2 / 2.0 秒
			e["tick_n"] = int(e.get("tick_n", 0)) + 1
			# 12-03 弹密度（协调人审 695bbce2c 第 4 条：满屏小黄弹太散）：12 枚螺旋 → 2 组 × 3 枚（组内间隔 7°，两组至少隔 60°，组心不朝队长；用户 12-22 定：背景弹用小档，档位 2 → 0，成组不变）
			var nj: int = cnt_k(e, 3)   # 12-22 docs/448 D1：间隔 ÷ boss/twin_dens、组数 × twin_src、每组枚数 × twin_cnt
			for a in _cluster_dirs(e, cnt_k(e, 2, "src"), deg_to_rad(60.0)):
				for j in nj:
					shot(e, e.pos, float(a) + deg_to_rad(7.0) * (float(j) - float(nj - 1) * 0.5), 70.0, 0, 0.03, {"life": 5.0, "lay": "刻度"})   # 小档（用户 12-22 定；12-03 起曾用大档补当量）
	var c := _ctl(e)
	var m = mate_of(e)
	if _khan(e) or m == null or m.dead:
		c.phase = _phase(e, m)
	# 一王倒下：定格演出 3 秒，之后决胜
	if e.has("twin_id") and m == null and not e.get("decisive", false):
		if c.fall.is_empty():
			_on_fall(e, c)
		if g.t >= float(c.decisive_t):
			_go_decisive(e)
		else:
			e.invuln = true
			e.pos = e.get("hold_pos", e.pos)
			if _form():
				_call_steed(e, c)
			return
	if e.get("decisive", false):
		if _riding(e):
			g._white_alive[str(e.foot_tex)] = g.t   # 手机端按在场的帧条名释放贴图：步行那套倒下时还要用，别放掉
			e.spd = 0.0 if g.t < float(e.get("plant_t", 0.0)) else float(e.ride_spd)
		e.invuln = false
		_deflect(e, c)
	if g.t < float(c.start) + 3.0:
		_intro(e, c)
		return
	var role := _role(e, c, m)
	e["role"] = role
	if m != null:
		e["mate_last_pos"] = m.pos
	_tick_ult(e, c, m, dt)
	if float(e.get("duel_lock", 0.0)) > g.t:
		e.pos = e.get("hold_pos", e.pos)
	else:
		_tick_pos(e, c, m, role, dt)
	_tick_fervor(e)
	if role == "attack" and g.t >= float(c.swap_t) and not e.has("ult"):
		_start_ult(e, m, "drag")
		note_cast(e, "征服" if _khan(e) else "敕令")   # 量具记账（一幕拖圈大招不走 cast / 冷却表）
		return
	if _khan(e):
		_director(e, c, m)
		_tick_river(e, c, dt)
		_tick_ride(e)
	_tick_trail(e)
	_tick_hourglass(e)
	if e.has("ult") or e.get("duel_lock", 0.0) > g.t:
		return
	if role == "support":
		_support(e)
		return
	var mid: bool = _riding(e) and g.t < float(e.get("busy_t", 0.0))   # 骑着的招要打两下：打完才接终局大招和纵马
	if role == "solo" and g.t >= float(e.get("final_t", 0.0)) and float(e.get("final_t", 0.0)) > 0.0 and not mid:
		_final_ult(e)
		return
	# 11-30 角色节奏「二重奏」（docs/393 §15.8）：二 / 三幕两王都在场时一问一答——轮到谁谁出招，出完把话头交给对方，
	# 间隔二幕 1.8 秒、三幕 1.4 秒（逐渐加快；11-30 试跑 2.5 / 2.0 时空窗 3.5 秒偏长）；一幕本来就是主攻 / 牵制轮换，决胜只剩一王，不受限。
	# 原作：征服初始 10、敕令初始 25，两招天生错开 15 秒
	var duet: bool = m != null and int(c.phase) >= 1 and role != "solo"
	var free: bool = duet and _form() and int(c.phase) == 2 and m.has("ult")   # 三幕：一位在蓄拖圈大招，另一位不再干等，照样出招（招式令牌被蓄招那位占着，这里自己看能不能动）
	if free and not ready:
		ready = [e.get("wind", 0.0), e.stun, e.get("channel", 0.0), e.get("dash_t", 0.0), e.get("break_t", 0.0)].all(func(x): return float(x) <= 0.0)
	if duet and not free and (g.t < float(c.get("turn_t", 0.0)) or (str(c.get("turn", "khan")) != _nm(e) and g.t < float(c.get("turn_t", 0.0)) + 3.0)):   # 轮到的那位 3 秒都出不了招，就让给对方
		return
	var b0: float = float(e.get("busy_t", 0.0))
	pick(e, ready, dir, dist)
	if free and float(e.get("busy_t", 0.0)) != b0:
		e.busy_t = float(e.busy_t) + FREE_GAP
	elif duet and float(e.get("busy_t", 0.0)) != b0:
		c.turn = _nm(m)
		c.turn_t = g.t + (1.4 if int(c.phase) >= 2 else 1.8) * float(e.get("cd_k", 1.0))   # 12-22 D1：二重奏换手间隔也乘 cd_k
	if _khan(e) and role != "support" and dist > 380.0 and g.t >= float(e.get("ride_t", 0.0)) and not (_riding(e) and g.t < float(e.get("busy_t", 0.0))):
		e.ride_t = g.t + (5.0 if _riding(e) else 7.0)
		var w := w_stab(e, (g.ppos - e.pos).angle(), 460.0, 34.0, 0.7, 0.10, "", {"track": 0.16, "fit_len": true})   # 纵马（不算招）；锁定 0.54 ≥ (34 + 12) ÷ 105 + 0.1 = 0.538（12-22 四次复核：追踪 0.2 → 0.16）
		if _riding(e):
			e.busy_t = g.t + 1.6
			_gallop(e, w)
		elif _acts():
			pose(e, 0.7, "command", {"hold": 0.35, "fx": g.ppos.x - e.pos.x})


## 备一条动作帧条，一次只做一样：先读图和白影，再叫一次才做描边；都有了返回 true。等第一次画到那一帧现做，合起来要卡 10–40 毫秒
func strip_in(n: String) -> bool:
	var had: bool = g.tex.has(n + "_white")
	var t: Texture2D = g.world._lazy_tex(n)
	if t == null:
		return true
	if not g.tex.has(n + "_white"):   # 图是别处先读进来的（站、走、攻击），白影还没做。不补上的话身上没有轮廓；这时去取描边，还会记成「空」，往后一直没有
		g.tex[n + "_white"] = Art.white_of(t)
	if not Cfg.outline or Cfg.mobile_web() or n.get_slice("_", n.count("_")) in ["arc", "smear", "steed"]:   # 手机网页先省内存，描边画到再做；后三样不描边
		return true
	if had:
		g.world._outline_tex(n, Art.enemy_frames(n, 1))
	return had


## 上场就要用的动作帧条，从尾上取：开场对撞的几条最先。骑着的那套等定格时再备（_on_fall）。登场前 30 秒就一条条备起（twin_canon.gd get_ready）
func first_strips(tex: String) -> Array:
	if not _acts():
		return [tex + "_command"] if tex == "e_sami_khan" and Bal.v("boss/khan_cavalry", 0.0) > 0.0 else []
	var l: Array = BossPose.strips(tex).filter(func(n): return not str(n).contains("_ride_") and not _is_duel(str(n)))
	return [tex + "_attack", tex + "_move", tex] + l + duel_strips(tex)   # 站、走、攻击三条本来就读了，差白影和描边


## 开场对撞就要用的几条（换形态开着才有）：蓄势、冲砍、震退，加上刀光和冲刺的横丝（这两样不算动作，登记表里没标）
func duel_strips(tex: String) -> Array:
	return ([tex + "_arc", tex + "_smear"] + BossPose.strips(tex).filter(func(n): return _is_duel(str(n)))) if _form() else []


## 身上这会儿点的是不是这个动作。render/boss_pose_sync 开着时点名排在 pose_q 里，不写 sfx_pose
func _posing(e: Dictionary, act: String) -> bool:
	return (e.get("pose_q", []) if BossPose.on_e(e) else [e.get("sfx_pose", {})]).any(func(sp): return str(sp.get("act", "")) == act)


func _is_duel(n: String) -> bool:
	return n.ends_with("_reel") or n.contains("_clash_")


## ---- 开场：两王从营地冲到场中撞一次，各退回（3 秒，不出招）
func _intro(e: Dictionary, c: Dictionary) -> void:
	var el: float = g.t - float(c.start)
	var cp: Vector2 = center(e)
	var camp: Vector2 = _camp(e)
	var mid: Vector2 = cp + (camp - cp).normalized() * 30.0
	var p: Vector2
	if _form():   # 先在营地摆好架势再冲，撞完各自被震退（docs/448 §10.12）；真实位置照旧匀速走，这几秒两位打不到人、也打不着
		var v: Vector2 = (camp - cp).normalized()
		if not e.has("intro_duel"):
			e["intro_duel"] = false
			pose(e, maxf(0.05, 1.2 - el), "clash", {"hold": 0.1, "fx": -v.x})
			var fx0 = g.mech("fx")
			if fx0 != null:
				var off: Vector2 = _soles(e) - (e.pos as Vector2)
				fx0.canon.duel.stand(e, camp + off, camp + off, cp + off, cp + off + _clash_at(e, v, 0), cp + off + v * 150.0, float(c.start) + 1.2, float(c.start) + 2.2, null, _khan(e))
		elif not e.intro_duel and el >= 1.35:
			e["intro_duel"] = true
			if _posing(e, "clash"):   # 演示里开场没演完就点了别的招：别顶掉人家的动作
				pose(e, 0.0, "reel", {"hold": 0.3, "fx": -v.x})
	elif _acts() and not e.get("intro_pose", false):   # 举着兵器冲，撞上那一刻挥平
		e["intro_pose"] = true
		pose(e, maxf(0.05, 1.2 - el), "command", {"hold": 0.4, "fx": (mid - camp).x})
	if not e.has("pose_warm"):   # 登场前没读完的（演示、测试台没有那 30 秒）在这几秒里接着读，两位错开
		e["pose_warm"] = first_strips(str(e.tex))
		e["pose_wt"] = el + (0.0 if _khan(e) else 0.03)
	if not e.pose_warm.is_empty() and el >= float(e.pose_wt):
		e["pose_wt"] = el + 0.06
		if strip_in(str(e.pose_warm.back())):
			e.pose_warm.pop_back()
	if el < 1.2:
		p = camp.lerp(mid, el / 1.2)
	elif el < 1.4:
		p = mid
		if not e.get("intro_hit", false) and _khan(e):
			e.intro_hit = true
			g.vfx.shake_screen(0.3)
			if _form():
				pass   # 交上那一下由 twin_duel.gd 放
			elif _canon():
				_fx("clash", cp)
			else:
				g.fx.append({"kind": "ring", "pos": cp, "r": 160.0, "life": 0.5, "max": 0.5, "col": Color(0.95, 0.85, 0.6)})
	else:
		p = mid.lerp(cp + (camp - cp).normalized() * 150.0, clampf((el - 1.4) / 0.8, 0.0, 1.0))
	e.pos = p
	e.hold_pos = p
	e.invuln = true
	if el >= 2.9:
		e.invuln = false


## ---- 站位：牵制王回营地、面朝主攻王；路加控场时离队长 300–420；两王相距 <200 互相推开
func _tick_pos(e: Dictionary, c: Dictionary, m, role: String, dt: float) -> void:
	var want = null
	if e.has("walk_to"):
		want = e.walk_to
	elif role == "support":
		want = _camp(e)
	elif role == "field":
		var d: float = e.pos.distance_to(g.ppos)
		if d < 300.0:
			want = g.ppos + (e.pos - g.ppos).normalized() * 340.0
		elif d > 420.0:
			want = g.ppos + (e.pos - g.ppos).normalized() * 380.0
	if want != null:
		var hp: Vector2 = e.get("hold_pos", e.pos)
		hp += ((want as Vector2) - hp).limit_length(float(e.spd) * 1.6 * dt)
		e.hold_pos = g.combat.arena_clamp(hp, 80.0)   # 离圈边 ≥80（docs/38 §1.7）；12-22 三次复核 verify-mid-twin:M3：原 40，boss_ai 的 80 夹边被这里写回盖掉、切到不驱动那帧再跳最多 40 px
		e.pos = e.hold_pos
	else:
		e.hold_pos = e.pos
	if m != null and e.pos.distance_to(m.pos) < 200.0 and g.t >= float(e.get("shove_t", 0.0)):
		e.shove_t = g.t + 1.0
		e.kb = (e.pos - m.pos).normalized() * 220.0


## ---- 大招（征服 / 敕令）：mode = drag（圈先画在队长身上，以 130 px/秒追队长 2.1 秒，落定前 2.5 秒锁定，见 DRAG_*）/ mate（画在另一个王脚下、跟着他，落定前 0.7 秒锁定）/ leader（决胜：瞄队长，出现即锁定）
func _start_ult(e: Dictionary, m, mode: String) -> void:
	var nm: String = "征服" if _khan(e) else "敕令"
	var dur: float = DRAG_DUR if mode == "drag" else ULT_DUR
	if e.get("decisive", false):
		nm = "决胜·" + nm
		mode = "leader"   # 决胜只剩一王，不拖圈（实战走不到这里，只有演示招表会；原来按 drag 追、只锁 0.7 秒）
		dur = 2.5         # (240 + 12) ÷ 105 + 0.1
	var p: Vector2 = g.ppos if mode != "mate" or m == null else _foot(m)
	var w := w_circle(e, p, ULT_R, dur, 0.30, nm, {"lock": true})
	dur = float(w.dur)   # 难度放宽预警（boss_warn > 1）时预警会拉长：按实际落地时间算锁定，不提前清 e.ult
	e["ult"] = {"w": w, "mode": mode, "t0": g.t, "dur": dur, "lock": DRAG_LOCK if mode == "drag" else ULT_LOCK}
	pose(e, dur, _act("conquer" if _khan(e) else "edict"))
	e.channel = dur
	_quiet_both(e, dur + BG_QUIET)
	if m != null and mode == "drag":
		m["walk_to"] = e.pos + ((m.pos as Vector2) - e.pos).normalized() * 280.0   # 牵制王起身走来接手，停在离施放者 280 处（不理主轴时圈砸不到他）
	w.cb = func(ww): _ult_land(e, ww)


## 王的着地点（影子中心 = pos + (0, 0.8 r)，同 world._draw_shadows）：大招圈砸没砸到另一个王按这点判，mate 模式的圈心也画在这里（画即判）
func _foot(m: Dictionary) -> Vector2:
	return (m.pos as Vector2) + Vector2(0.0, 0.8 * float(m.r))


func _tick_ult(e: Dictionary, _c: Dictionary, m, dt: float) -> void:
	var u = e.get("ult")
	if not (u is Dictionary):
		return
	var w: Dictionary = u.w
	var left: float = float(u.dur) - (g.t - float(u.t0))
	if left > float(u.get("lock", ULT_LOCK)):
		match str(u.mode):
			"drag":
				w.pos = (w.pos as Vector2) + (g.ppos - (w.pos as Vector2)).limit_length(DRAG_SPD * dt)
			"mate":
				if m != null:
					w.pos = _foot(m)
	elif str(u.mode) == "drag" and not u.has("locked"):
		u["locked"] = true
		if m != null:
			m["walk_to"] = m.pos   # 圈锁定，来接手的王也站住：锁定 2.5 秒里他还能走约 216 px（54 × 1.6），会自己走出已经拖到他身上的圈
		if spill_x(e) > 0.0 and _form() and _stage(e) == 2:   # 三幕先露一手：锁定以后圈心往外漫，决胜的大圈漫得更多
			for k in 3:
				later(e, 0.35 + BREW_GAP * float(k), func(): _brew_spill(e, w))
	if left <= -0.3:
		e.erase("ult")
		if m != null:
			m.erase("walk_to")


func _ult_land(e: Dictionary, w: Dictionary) -> void:
	var c := _ctl(e)
	var m = mate_of(e)
	var hit := false
	if m != null and g.combat.ground_d(_foot(m), w.pos) < float(w.r) + float(m.r) * 0.5:
		# 12-22 二次复核 twin:F4：按地面椭圆判（原来欧氏圆，圈正上 / 正下方多判约 80 px）；三次复核 verify-mid-twin:M2：按王的着地点
		# （_foot，影子中心；队长判定也按脚下）判，原按身体中心，圈下沿外约 30 px 仍算中、上沿要进圈约 11 px
		hit = true
		var st: float = _stun() if str(e.get("ult", {}).get("mode", "")) != "mate" else 1.5   # 二幕双大招互瞄是白给的窗口，缩到 1.5 秒
		g.combat.start_break(m, st)
		vuln(m, st, _window() / _guard() / maxf(0.01, Bal.v("boss/break_mult", 1.4)))
		m.erase("walk_to")
	if spill_x(e) > 0.0 and _form() and _stage(e) >= 2:
		var mv: String = _ult_name(e)
		spill_clear(func(b): return str(b.spill) == mv)   # 蓄力时漫出来的那些
	if spill_x(e) > 0.0 and not e.get("decisive", false):
		_ult_spill(e, w)
	elif spill_x(e) > 0.0 and _form():
		_final_spill(e, w)
	if e.get("decisive", false):
		vuln(e, 1.5, 1.5)
		if _canon():
			_fx("answer", w.pos)   # 倒下那位留在场上的兵器应一声：剑亮一颗金星 / 刀引一道雷
		else:
			# 带对方的标志（只改画面）：哈兰砸地多一道金色光柱，路加落下多一圈暗红鞭痕
			g.fx.append({"kind": "ring", "pos": w.pos, "r": float(w.r) * 0.6, "life": 0.8, "max": 0.8,
				"col": Color(1.0, 0.85, 0.3) if _khan(e) else Color(0.75, 0.2, 0.18)})
	if int(c.phase) == 0 and str(c.attacker) == _nm(e) and m != null:
		c.attacker = _nm(m)
		c.swap_t = g.t + (_stun() + 8.5 if hit else 9.0)
		_music("swap", str(c.attacker))
	if str(e.get("ult", {}).get("mode", "")) == "mate":
		e.duel_lock = g.t + 0.5


## ---- 牵制王只放小件（一次 1 个图案、弹体可见半径 ≤12）
func _support(e: Dictionary) -> void:
	if q_hold(e, "small_t"):
		return   # 12-22 第三步补充 P0（§19 #3）：主攻王放大招 / 合招 / 弹图案招时牵制王的小件也让路（暂停计时；路加的 12 枚螺旋和历盘最容易混）
	if _acts() and not e.get("small_pose", false) and g.t >= float(e.get("small_t", 0.0)) - 0.5:
		e["small_pose"] = true   # 放之前 0.5 秒起手；路加的手一直举着，一拍一握；哈兰只是横斩甩出去——「举刀」留给号令，看见举刀就知道有人要冲
		pose(e, float(e.get("small_t", 0.0)) - g.t, "" if _khan(e) else "cast", {"hold": 1.5})
	if g.t < float(e.get("small_t", 0.0)):
		return
	e.erase("small_pose")
	var lite: bool = _form()   # 一幕收一点：一幕全场一半以上是牵制王这几样小件，显得比后面几幕还满
	e.small_t = g.t + (3.2 if lite else 2.0) / dens_k(e)   # 12-22 D1：÷ boss/twin_dens
	if _khan(e):
		var a: float = (g.ppos - e.pos).angle()
		var nk: int = cnt_k(e, 2 if lite else 3)   # 12-22 D1：× boss/twin_cnt
		for k in nk:
			shot(e, e.pos, a + (float(k) - float(nk - 1) * 0.5) * 0.06, 260.0, 1, 0.10, {"life": 3.0, "lay": "支援"})   # 鞭梢单发（12-07：5 → 3 发，见 range）
	else:
		_spiral(e, cnt_k(e, 8 if lite else 12), 150.0, 0.10, g.rng_enemy.randf() * TAU, 0.05, {"hold": 0.6, "life": 4.0, "lay": "支援"}, cnt_k(e, 12))   # 12-07：24 → 12 枚（旋臂时长不变）   # 历盘小件（12-03：正圆 → 螺旋）


## ---- 二 / 三幕导演（只在哈兰的 step 里跑）
## 12-22 docs/448 B12：起合招 / 双大招 / 对决 / 拖圈之前查两王都空着（_both_free），不空就顺延（计时器留在到点，下一帧再试）；
## 起手后给出手的王记账（_dir_mark：冷却 / used_t / busy_t，二重奏话头顺延到占用结束）。原来只看哈兰自己的大招，
## 被借刀砸晕的王照样被拉去出王令 / 沙漏、在对决里冲锋，晕眩窗口被吃掉。
## 12-22 docs/448 D1：导演计时（双大招 15 / 首次 8、合招 8、对决 12 / 首次 6、拖圈 15）÷ boss/twin_dens（缺省 1）
func _director(e: Dictionary, c: Dictionary, m) -> void:
	if m == null or e.has("ult"):
		return
	var ph: int = int(c.phase)
	if ph == 1:
		if g.t >= float(c.double_t) and float(c.double_t) > 0.0 and _both_free(e, m):
			c.double_t = g.t + 15.0 / dens_k(e)
			_start_ult(e, m, "mate")
			_start_ult(m, e, "mate")
			e.walk_to = m.pos
			m.walk_to = e.pos
			_dir_mark(c, e, "征服", 12.0, ULT_DUR)
			_dir_mark(c, m, "敕令", 12.0, ULT_DUR)
			_music("both")
			return
		if float(c.double_t) <= 0.0:
			c.double_t = g.t + 8.0 / dens_k(e)
		if g.t >= float(c.combo_t) and _both_free(e, m):
			c.combo_t = g.t + 8.0 / dens_k(e)
			c.combo_i = int(c.combo_i) + 1
			_pair(e, m, c, int(c.combo_i) % 2 == 1)
	elif ph == 2:
		if not c.armies_done:   # 12-03 §16.7：三幕开场的「两军」删（和可汗冲阵同读法），只留开场延时
			c.armies_done = true
			c.duel_t = g.t + 6.0 / dens_k(e)
			return
		if g.t >= float(c.duel_t) and _both_free(e, m):
			c.duel_t = g.t + 12.0 / dens_k(e)
			_duel(e, m)
			_dir_mark(c, e, "对决", 12.0, 3.0)
			_dir_mark(c, m, "对决", 12.0, 3.0)
		if (c.river.is_empty() or g.t > float(c.river.get("until", 0.0)) + 8.0) and (not _form() or (e.pos as Vector2).distance_to(m.pos) >= 240.0):   # 对决刚撞完两位只隔 60：等走开了再起，不然河缩成一坨
			_sand_river(e, m)
		if g.t >= float(c.swap_t) and _both_free(e, m):
			c.swap_t = g.t + 15.0 / dens_k(e)
			var caster = e if int(c.combo_i) % 2 == 0 else m
			c.combo_i = int(c.combo_i) + 1
			_start_ult(caster, e if caster == m else m, "drag")
			_dir_mark(c, caster, "征服" if _khan(caster) else "敕令", 12.0, DRAG_DUR)
		if _form() and g.t >= float(c.get("pair_t", 0.0)) and float(c.duel_t) - g.t >= PAIR_ROOM and _both_free(e, m):   # 二幕的合招接着来；combo_i 三幕拿去数拖圈大招了，另记一个
			c["pair_t"] = g.t + PAIR_GAP / dens_k(e)
			c["pair_n"] = int(c.get("pair_n", 0)) + 1
			_pair(e, m, c, int(c.pair_n) % 2 == 1)


## 两样合招轮着来：单数「影下冲阵」= 王令 + 可汗冲阵（12-03 §16.7：日晷删，路加区域第 3 招），双数「沙漏鞭笞」= 沙漏 + 战意鞭笞
func _pair(e: Dictionary, m: Dictionary, c: Dictionary, odd: bool) -> void:
	if odd:
		_dir_mark(c, m, "王令", 10.0, _edict(m, Vector2.ZERO, -1.0))   # −1：这里不出时砂（docs/448 §8.1「不堵路」）
		later(e, 1.5, func(): _cavalry(e, Vector2.ZERO, -1.0))
		_dir_mark(c, e, "可汗冲阵", 12.0, 1.5 + 1.4)   # 冲阵 1.5 秒后起手（_cavalry 占 1.4）
		_quiet_both(e, 1.5 + 1.0 + BG_QUIET)   # 冲阵 1.5 秒后起手、预警 1.0 结算
	else:
		_dir_mark(c, m, "沙漏", 10.0, _hourglass(m, Vector2.ZERO, 0.0))
		later(e, 0.8, func(): _lash3(e, Vector2.ZERO, 0.0))
		_dir_mark(c, e, "战意鞭笞", 9.0, 0.8 + 0.8 + 0.8 * 3.0)   # 0.8 秒后起手；_lash3 占 0.8 + 间隔 × 3（间隔 0.8 → 0.6，按最长记）
		_quiet_both(e, 2.2 + BG_QUIET)   # 沙漏下半 2.2 秒落沙；战意鞭笞自己再续


## 两王都空着：没在蓄大招（ult）、没在对决硬直（duel_lock）、没在被砸晕的破绽里（break_t）、没在出招占用里（busy_t）
func _both_free(e: Dictionary, m) -> bool:
	for k in [e, m]:
		if not (k is Dictionary):
			return false
		if k.has("ult") or float(k.get("duel_lock", 0.0)) > g.t or float(k.get("break_t", 0.0)) > 0.0 or float(k.get("busy_t", 0.0)) > g.t:
			return false
	return true


## 导演起的招记到出手的王身上（同 pick 的记账：冷却 × cd_k、used_t、busy_t），二重奏话头顺延到占用结束
func _dir_mark(c: Dictionary, k: Dictionary, nm: String, cd: float, busy: float) -> void:
	note_cast(k, nm)   # 量具记账（导演起的招不走 cast）
	_cd(k, nm, cd * float(k.get("cd_k", 1.0)))
	if not k.has("used_t"):
		k["used_t"] = {}
	k.used_t[nm] = g.t
	k.busy_t = maxf(float(k.get("busy_t", 0.0)), g.t + busy)
	c["turn_t"] = maxf(float(c.get("turn_t", 0.0)), float(k.busy_t))


func moves(e: Dictionary) -> Array:
	var c := _ctl(e)
	var role := str(e.get("role", "attack"))
	if role == "solo":
		if _khan(e):
			return [["天途", 10.0, 0.0, 9999.0, _skyway], ["鞭扫", 4.0, 0.0, 9999.0, _sweep], ["鞭梢", 6.0, 0.0, 9999.0, _whip_tip]] + ([["可汗冲阵", 12.0, 0.0, 9999.0, _cavalry]] if _riding(e) else [])
		return [["万历", 10.0, 0.0, 9999.0, _myriad], ["瞬身", 8.0, 0.0, 9999.0, _blink], ["历盘", 8.0, 0.0, 9999.0, _dial_ring]] + ([["王令", 10.0, 0.0, 9999.0, _edict]] if _riding(e) else [])
	var ph: int = int(c.phase)
	if ph == 2 and _form():
		var m = mate_of(e)
		if m != null and m.has("ult"):   # 另一位在蓄拖圈大招：只出不挪窝、不封路的（瞬身会从圈底下跑掉、借不成刀；冲阵的马缝和出圈的路撞在一起）
			return [["鞭扫", 4.0, 0.0, 9999.0, _sweep], ["鞭梢", 6.0, 0.0, 9999.0, _whip_tip]] if _khan(e) else [["逆历", 9.0, 0.0, 9999.0, _reverse], ["历盘", 8.0, 0.0, 9999.0, _dial_ring]]
	if _khan(e):
		if ph == 0:
			return [["鞭扫", 4.0, 0.0, 9999.0, _sweep], ["鞭梢", 6.0, 0.0, 9999.0, _whip_tip]]
		if ph == 1:
			return [["战意鞭笞", 9.0, 0.0, 9999.0, _lash3], ["鞭扫", 4.0, 0.0, 9999.0, _sweep], ["鞭梢", 6.0, 0.0, 9999.0, _whip_tip]]
		# 12-03 §16.7：鞭影删（哈兰近战第 3 招），三幕换可汗冲阵（召唤片影骑，找缝）
		return [["可汗冲阵", 12.0, 0.0, 9999.0, _cavalry], ["鞭扫", 4.0, 0.0, 9999.0, _sweep], ["鞭梢", 6.0, 0.0, 9999.0, _whip_tip]]
	if ph == 0:
		return [["历盘", 8.0, 0.0, 9999.0, _dial_ring], ["瞬身", 8.0, 0.0, 9999.0, _blink], ["王令", 10.0, 0.0, 9999.0, _edict]]
	if ph == 1:
		return [["历盘", 8.0, 0.0, 9999.0, _dial_ring], ["王令", 10.0, 0.0, 9999.0, _edict]]
	return [["逆历", 9.0, 0.0, 9999.0, _reverse], ["历盘", 8.0, 0.0, 9999.0, _dial_ring], ["瞬身", 8.0, 0.0, 9999.0, _blink]]


func all_moves(e: Dictionary) -> Array:
	var a: Array
	if _khan(e):
		a = [["鞭扫", 4.0, 0.0, 9999.0, _sweep], ["鞭梢", 6.0, 0.0, 9999.0, _whip_tip], ["可汗冲阵", 12.0, 0.0, 9999.0, _cavalry], ["战意鞭笞", 9.0, 0.0, 9999.0, _lash3],
			["天途", 10.0, 0.0, 9999.0, _skyway], ["流沙", 14.0, 0.0, 9999.0, _m_river],
			["对决", 12.0, 0.0, 9999.0, _m_duel], ["征服", 12.0, 0.0, 9999.0, _m_ult]]
	else:
		# 12-22：逆历挪到历盘后面。逆历倒放的是历盘的弹（_lion_shot）；历盘弹按寿命散掉（显形 0.5 + 飞 3.625，6 层在 0–2.5 秒放出，最后一层约 6.6 秒散），
		# 演示（sami_fx_demo --ai）/ BOSSMOVES 按这张表顺序放（招间隔 max(占用, 1) + 1.4，历盘后 3.8 秒），原来隔 13 秒凑不够 3 颗、逆历放不出。
		# 实战三幕招表 [逆历, 历盘, 瞬身]：逆历要场上还有 ≥3 颗路加记下的弹才放得出（否则轮到下一招）；历盘占用 2.4 秒、二重奏换手 1.4 秒，
		# 一般在历盘起手后 2.8–3.4 秒起才轮到逆历（看哈兰那手：鞭梢 2.8 / 冲阵 3.0 / 鞭扫 3.4；招式令牌持续 dur + 0.6），哈兰拖到 3 秒末出鞭扫时最长约 6.4 秒
		# （12-22 二次复核 twin:F9 改正：原写 2.8–4.4 秒、最长 5.8 秒，漏算令牌）；逆历出手门槛只数 0.6 秒后还在场的弹（life > 0.7，二次复核 M2）
		a = [["历盘", 8.0, 0.0, 9999.0, _dial_ring], ["逆历", 9.0, 0.0, 9999.0, _reverse], ["瞬身", 8.0, 0.0, 9999.0, _blink], ["王令", 10.0, 0.0, 9999.0, _edict],
			["沙漏", 10.0, 0.0, 9999.0, _hourglass], ["万历", 10.0, 0.0, 9999.0, _myriad], ["敕令", 12.0, 0.0, 9999.0, _m_ult]]
	return a


func _m_ult(e: Dictionary, _dir: Vector2, _d: float) -> float:
	_start_ult(e, mate_of(e), "drag")
	return float(e.ult.dur)


func _m_armies(e: Dictionary, _dir: Vector2, _d: float) -> float:
	_armies(e)
	return 1.5


func _m_river(e: Dictionary, _dir: Vector2, _d: float) -> float:
	_sand_river(e, mate_of(e))
	return 1.0


func _m_duel(e: Dictionary, _dir: Vector2, _d: float) -> float:
	var m = mate_of(e)
	if m == null:
		return -1.0
	_duel(e, m)
	return 3.0


## 12-22 docs/448 D1：双王密度键两只共用 boss/twin_dens / twin_cnt / twin_src（沙流、刻度、支援小件、导演计时）
func knob_key(_e: Dictionary) -> String:
	return "twin"


## 12-22 docs/448 D1：主轴三个常量改读键（缺省 = 常量现值）
func _guard() -> float:
	return Bal.v("boss/twin_guard", GUARD)


func _window() -> float:
	return Bal.v("boss/twin_window", WINDOW)


func _stun() -> float:
	return Bal.v("boss/twin_stun", STUN_T)


## ---- 主轴收益（docs/392 §15.4 A 原拟平时 ×0.6、决胜 ×0.7）：现平时 × GUARD（boss/twin_guard，0.44）、决胜 × decisive.taken（现 1.0；换形态开着 × FORM_TAKEN）；取值见 docs/393 §20.4
func base_taken(e: Dictionary) -> float:
	if e.get("decisive", false):
		if _form():
			return Bal.v("boss/twin_form_taken", FORM_TAKEN)
		return float(D.ENEMIES[e.type].get("decisive", {}).get("taken", 0.7))
	return _guard()


## 先倒下的王不掉额外奖励（docs/393 §8 第 7 条，enemies.json first_down_reward false）：经验清零；12-22 二次复核 twin:F5：另标 first_down，
## combat.kill 据此不掉 Boss 宝箱 / 12 × 20 经验 / 源石锭 / 磁铁 / 回复（后两样也不掷骰）、不记中期 Boss 倒下，meta.run_reward 也不算中期 Boss（原来只清了 e.xp）
func on_lethal(e: Dictionary) -> bool:
	if _riding(e):
		_dismount(e)
	if not bool(D.ENEMIES[e.type].get("first_down_reward", true)) and mate_of(e) != null:
		e.xp = 0.0
		e["first_down"] = true
	return false


## 12-22 docs/448 第三步补充 B17：先倒下的是 g.final_boss（正式局 = 哈兰，spawner 记 group[0]）而另一位还在 → final_boss 交给剩下那位。
## 原来哈兰先倒时 game.gd 按 final_boss.dead 当帧判胜，路加的定格演出和决胜整段不演（测试台也按 S.WIN 记胜）
func on_kill(e: Dictionary) -> void:
	var m = mate_of(e)
	if g.final_boss != null and is_same(g.final_boss, e) and m is Dictionary and not m.dead:
		g.final_boss = m


## 哈兰【战意】：每打中队长一次 +1 层（最多 10），4 秒没打中清零；战意鞭笞的间隔随层数缩短
func on_hit_leader(e: Dictionary) -> void:
	if not _khan(e):
		return
	e["fervor"] = mini(10, int(e.get("fervor", 0)) + 1)
	e["fervor_t"] = g.t


func _tick_fervor(e: Dictionary) -> void:
	if int(e.get("fervor", 0)) > 0 and g.t - float(e.get("fervor_t", 0.0)) > 4.0:
		e.fervor = 0


## ---- 一王倒下（docs/393 §13.5）
func _on_fall(e: Dictionary, c: Dictionary) -> void:
	var fallen_pos: Vector2 = e.get("mate_last_pos", e.pos)
	c.fall = {"pos": fallen_pos, "who": "lion" if _khan(e) else "khan", "t0": g.t}
	c.decisive_t = g.t + 3.0
	e.hold_pos = e.pos
	e.sq = []
	e.erase("pose_q")   # 撤掉的招不再比划（只给画面）
	e.erase("ult")
	e.erase("hourglass")   # 没翻完的沙漏撤掉：定格 3 秒里它不走，留着的话进决胜那一帧两半边一起结算，站在里面的队长凭空吃一下 14%
	# 12-22 四次复核：接手 / 互瞄的站位（walk_to）只有施放者自己的大招步骤会清，施放者中途倒下就没人清，剩下那位整个决胜钉在接手点上（快检 twin_down）
	e.erase("walk_to")
	var f = g.enemies_sys.by_id(int(e.get("twin_id", -1)))
	if f is Dictionary:
		f.erase("walk_to")
	g.warns = g.warns.filter(func(w): return not is_same(w.owner, e))
	for b in g.ebullets:   # 两位的弹都清（docs/393:1279、1388）：倒下那位没人再推进他的弹，留着的话没出发的会停在原地扣血
		if int(b.get("source_id", -1)) in [int(e.id), int(e.twin_id)]:
			b.life = 0.0
	g.vfx.stop(0.15, "twin_fall")
	if _form():
		if not (c.river as Dictionary).is_empty():
			c.river.until = minf(float(c.river.until), g.t)   # 流沙河少了一头，当场断流（画面从上游流干，twin_river.gd）：不留到定格以后接着推人、掉血
		e.stun = 0.0
		e.break_t = minf(float(e.get("break_t", 0.0)), 0.25)   # 撞完还在喘、刚被大招圈砸晕的也站直了送对方一程；定格里无敌，脚下的金圈一起收掉
		var n: String = str(e.tex) + "_ride"
		e["fr_want"] = true   # 照旧无敌，身上不罩那层蓝灰（world 画本体时认这个键）；头发上的火苗也靠它知道现在画的是哪一条
		var fdx: float = fallen_pos.x - _give_room(e, fallen_pos).x
		e["form_fx"] = signf(fdx) if absf(fdx) >= 60.0 else (1.0 if g.ppos.x >= e.pos.x else -1.0)   # 面朝倒下的那位；坐骑从背后来，不从那位身上踩过去
		var first: Array = [n + "_attack", n + "_move", n, n + "_mount", n + "_steed"]   # 从尾上备起，骑上去就要用的先来
		e["form_warm"] = BossPose.strips(n).filter(func(x): return not first.has(str(x))) + first
		e["form_ask"] = {}
		for x in e.form_warm:   # 一排进来就让后台线程先读着
			ask_strip(e.form_ask, str(x))
		pose(e, CALL_T, "command", {"fx": e.form_fx, "brk": true})   # 举起兵器送对方一程，挥下时把坐骑叫来
	elif _canon() and _acts():
		pose(e, 3.0, "command", {"brk": true})   # 举起兵器送对方一程，一直举到决胜开打那一刻挥下
	_music("fall")


## 和倒下那位叠在一起时退开一步，把地方让给他。先往自己这一侧退，贴着圈边退不开就换一侧。返回要站的地方
func _give_room(e: Dictionary, fp: Vector2) -> Vector2:
	var d: Vector2 = (e.pos as Vector2) - fp
	if absf(d.x) >= ROOM - 30.0 or absf(d.y) >= 130.0:
		return e.pos
	var to: Vector2 = e.pos
	var s: float = 1.0 if d.x >= 0.0 else -1.0
	for k in [s, -s]:
		var p: Vector2 = g.combat.arena_clamp(Vector2(fp.x + float(k) * ROOM, e.pos.y), 80.0)
		if absf(p.x - fp.x) > absf(to.x - fp.x) + 1.0:
			to = p
		if absf(to.x - fp.x) >= ROOM - 30.0:
			break
	var fxm = g.mech("fx")
	if fxm != null:
		fxm.canon.sidestep(e, to)
	e["room"] = [e.pos, to]
	return to


## 定格 3 秒里把坐骑叫来骑上去：兵器挥下（CALL_T）坐骑从背后跑来，UP_T 跑到跟前、翻身上去、人立，3 秒整前蹄落地。
## 骑着的帧条趁这时一样样备好（0.1 秒一样，二十来样，2.4 秒内备完）
func _call_steed(e: Dictionary, c: Dictionary) -> void:
	var el: float = g.t - float(c.fall.t0)
	if e.has("room"):   # 退开那一步：0.3 秒滑到位，越来越慢
		var u: float = clampf(el / 0.3, 0.0, 1.0)
		e.hold_pos = (e.room[0] as Vector2).lerp(e.room[1], 1.0 - (1.0 - u) * (1.0 - u))
		e.pos = e.hold_pos
		if u >= 1.0:
			e.erase("room")
	if not (e.form_warm as Array).is_empty() and el >= float(e.get("form_wt", 0.05)):
		e["form_wt"] = el + 0.1
		next_strip(e.form_warm, e.form_ask)
	if el >= CALL_T and not e.has("form_call"):
		e["form_call"] = true
		var fxm = g.mech("fx")
		if fxm != null:
			fxm.canon.ride.call_in(_nm(e), _soles(e), float(e.form_fx), float(c.fall.t0) + UP_T)
	if el >= UP_T and not _riding(e):
		_set_form(e)
		pose(e, float(c.decisive_t) - g.t, "mount", {"hold": 0.3, "fx": e.form_fx, "brk": true})


## 先交给后台线程读图，记在 ask 里（帧条名 → 路径）。网页没有线程，照旧轮到才读；无画面跑测试时也不用，那边的空渲染器几个线程同时建贴图会丢图
func ask_strip(ask: Dictionary, n: String) -> void:
	if OS.has_feature("web") or DisplayServer.get_name() == "headless" or g.tex.has(n) or ask.has(n):
		return
	var q: String = Art._packed_path(n + "@2x")
	if q != "" and ResourceLoader.load_threaded_request(q) == OK:
		ask[n] = q


## 从单子尾上取一条，备一样
func next_strip(l: Array, ask: Dictionary) -> void:
	var n: String = str(l.back())
	var _t = ResourceLoader.load_threaded_get(str(ask[n])) if ask.has(n) else null   # 拿在手里，下面读的时候直接就有
	ask.erase(n)
	if strip_in(n):
		l.pop_back()


## 脚底（world 画本体的那条地线）
func _soles(e: Dictionary) -> Vector2:
	return (e.pos as Vector2) + Vector2(0.0, 0.8 * float(e.r) + 6.0)


## 换成骑着的那套：帧条换掉，受击半径加大，脚底不挪
func _set_form(e: Dictionary) -> void:
	if _riding(e):
		return
	e["foot_tex"] = str(e.tex)
	for n in ["khan", "lion"]:
		_drop_poses("e_sami_" + n)
	e.tex = str(e.tex) + "_ride"
	g._load_enemy_tex(str(e.tex))
	e.pos.y -= (FORM_R - float(e.r)) * 0.8
	e.hold_pos = e.pos
	e["touch_r"] = float(e.r)
	e.r = FORM_R


## 一条动作帧条连白剪影有几 MB，骑着的那套合起来四五十 MB：叫坐骑时先把两位用不着的动作放掉，只留站、走、跪倒那几条（要再用会现读）
func _drop_poses(tex: String) -> void:
	for n in BossPose.strips(tex):
		if not str(n).contains("_ride") and not str(n) in [tex + "_death", tex + "_wound"]:
			g.tex.erase(n)
			g.tex.erase(str(n) + "_white")
			g.world._ol_cache.erase("%s#%d" % [n, Art.enemy_frames(str(n), 1)])
			Art.uncache(str(n))


## 骑着的倒下：坐骑带着空鞍往前跑开，本体换回步行那套（跪倒的帧条只有步行的）
func _dismount(e: Dictionary) -> void:
	var fxm = g.mech("fx")
	if fxm != null:
		fxm.canon.ride.bolt(_nm(e), _soles(e), 1.0 if float(e.fx) >= 0.0 else -1.0)
	e.tex = str(e.foot_tex)
	e.erase("foot_tex")
	g._load_enemy_tex(str(e.tex))   # 骑着的几秒里可能放掉了：倒下那一帧要直接取跪倒的帧条，白影也要补回来，不然没有轮廓
	g.ensure_white(str(e.tex))


func _go_decisive(e: Dictionary) -> void:
	e.decisive = true
	e.invuln = false
	# 12-22 四次复核：倒下前刚开的破绽窗口（4 秒 − 定格 3 秒，还剩不到 1 秒）不带进决胜
	e["vuln_until"] = 0.0
	e["break_ring_until"] = 0.0
	e.break_t = 0.0
	var dc: Dictionary = D.ENEMIES[e.type].get("decisive", {})
	e.spd = float(dc.get("spd", 100.0))
	e.cd_k = float(dc.get("cd_k", 0.6)) * Bal.v("boss/cd_x_" + str(e.type), 1.0)   # 12-22 docs/448 D1：再乘 cd_x（缺省 1）
	e.final_t = g.t + (0.5 if _form() else 6.0)   # 换形态开着：前蹄一落地就举兵器蓄终局大招（393 §13.4 的顺序，决胜·征服 → 天途、决胜·敕令 → 万历）。不补血以后决胜常常只有十来秒，排在 6 秒后多半等不到
	if _form():
		e["ride_spd"] = e.spd
		_set_form(e)   # 定格没演完就开打的（演示、测试台跳段）当场骑上
		while not (e.get("form_warm", []) as Array).is_empty():
			next_strip(e.form_warm, e.form_ask)
		e["fr_want"] = true
		e.channel = 0.5   # 前蹄落地站定，再动
		e.busy_t = g.t + 0.5   # 落地那一帧也别挑招，不然第一招轮不到终局大招
		Sfx.play("boom" if _khan(e) else "roar", -6.0, 0.8 if _khan(e) else 0.6, 0.0)
		var fxm = g.mech("fx")
		if fxm != null:
			fxm.canon.stomp(fxm, _nm(e), _soles(e))
		_land_spill(e)
	g.vfx.shake_screen(0.3)   # 12-22：头顶「决胜」飘字删掉（战斗中不弹提示，docs/393 §1.4 / §13.9）
	_music("decisive", _nm(e))


## 剩下那位的弹绕开倒下那位（r60）
func _deflect(e: Dictionary, c: Dictionary) -> void:
	if c.fall.is_empty():
		return
	var fp: Vector2 = c.fall.pos
	for b in g.ebullets:
		if b.life > 0.0 and int(b.get("source_id", -1)) == int(e.id):
			var d: Vector2 = b.pos - fp
			if d.length() < 60.0:
				b.pos = fp + d.normalized() * 60.0
				var t: Vector2 = d.orthogonal().normalized()
				if t.dot(b.vel) < 0.0:
					t = -t
				b.vel = t * b.vel.length()


## 终局大招（决胜每 15 秒）：蓄力 4.5 秒、r440 画在队长身上；锁定 (440 + 12) / 105 + 0.1 ≈ 4.4 秒，任何方向都能走出去
func _final_ult(e: Dictionary) -> void:
	e.final_t = g.t + 15.0
	var w := w_circle(e, g.ppos, 440.0, 4.5, 0.30, "决胜·" + ("征服" if _khan(e) else "敕令"))
	e.channel = 4.5
	if _acts():
		pose(e, float(w.dur), "conquer" if _khan(e) else "edict")
	e["ult"] = {"w": w, "mode": "leader", "t0": g.t, "dur": 4.5}
	note_cast(e, "决胜·" + ("征服" if _khan(e) else "敕令"))   # 量具记账
	_quiet_both(e, 4.5 + BG_QUIET)
	w.cb = func(ww): _ult_land(e, ww)
	if spill_x(e) > 0.0 and _form():
		for k in 6:
			later(e, BREW_T + BREW_GAP * float(k), func(): _brew_spill(e, w))


## ---- 招式余波（docs/448 §8.3，协调人 12-22；缺省关，见 sami_boss.spill）。都不走 _lion_shot：逆历不倒放余波。
## 哈兰 = 火星：顺着鞭子 / 马蹄的方向切向甩出去，先快后慢，沿挥动方向先后起。不指定弹形，就是他自己的米粒（中档 5、大档 7）：
## 原作他没有沙，12-23 从圆珠改过来（docs/448 §10.5 B）
const SPARK := {"acc": -60.0, "vmin": 130.0}


## 一绺火星：以 c 为中，顺着飞的方向 a 一排排排开，头尖、中间宽、尾巴细（1-2-3-…-2-1）。头先走、快一些，尾慢，越飞越长。
## 跟前一排对齐的那排错开半列、一次左一次右：米粒又长又窄，一颗嵌在前一排的空里，排得紧也不叠，也不成格子
## rows = 每排几颗，不给就照 _strand
func _sparks(e: Dictionary, mv: String, c: Vector2, a: float, n: int, tier: int, stay: float, v: float, hold: float, o := {}, rows := []) -> void:
	var rng: RandomNumberGenerator = g.rng_enemy
	if rows.is_empty():
		rows = _strand(e, n)
	var st: float = _spark_st(tier)
	var u := Vector2.from_angle(a)
	var side := 0.5
	for i in rows.size():
		var k: float = lerpf(1.12, 0.86, float(i) / float(maxi(1, rows.size() - 1)))
		var off := 0.0
		if (i + int(rows[i])) % 2 == 0:
			off = side
			side = -side
		for j in int(rows[i]):
			var q: Vector2 = c + (u * (float(rows.size() - 1) * 0.5 - float(i)) + u.orthogonal() * (float(j) - float(int(rows[i]) - 1) * 0.5 + off) * 0.96) * st
			spill(e, mv, q + u * rng.randf_range(-4.0, 4.0) + u.orthogonal() * rng.randf_range(-3.0, 3.0), a + rng.randf_range(-0.08, 0.08), v * k * rng.randf_range(0.95, 1.05), tier, stay,
				SPARK.merged({"hold": hold + 0.015 * float(i), "vmin": float(SPARK.vmin) * k}, true).merged(o, true))


## 一绺怎么排（同 spill_rows）；骑着时颗数多，一排最多还是 3 颗、往长里排：四颗一排的挤成一团，分不出一颗颗
func _strand(e: Dictionary, n: int) -> Array:
	if not _riding(e) or n <= 12:
		return spill_rows(n)
	var mid: Array = []
	mid.resize((n - 12) / 3)
	mid.fill(3)
	return [1, 2, 3, 3] + mid + [[2, 1], [2, 1, 1], [2, 2, 1]][(n - 12) % 3]


## 决胜多出来的一样：冲过、扑过的那条线上还没完。可汗的路上躺着火炭，路加的路上沙还在动：两撮，先贴地躺 LINE_LIE 秒，再顺着打过去的方向往前滚。
## 只有两颗宽、不往两边走：侧身躲开的人不受影响，只是那条线暂时不好再穿回来。from = 线头，ln = 线长，at(离线头多远) = 打到那里要几秒
func _line_spill(e: Dictionary, mv: String, from: Vector2, a: float, ln: float, at: Callable, most := 2) -> void:
	if not spill_on(e) or not _riding(e):
		return
	var u := Vector2.from_angle(a)
	var sg: Array = spill_seg(from, from + u * ln)
	if sg.is_empty():
		return
	var d: float = (sg[0] as Vector2).distance_to(sg[1])
	var nc: int = mini(most, 3 if d >= 540.0 else (2 if d >= 400.0 else 1))
	var n: int = mini(9, spill_n(e, 5))
	var rows: Array = [1]
	while n - rows.reduce(func(x, y): return x + y) >= 3:
		rows.append(2)
	for k in n - int(rows.reduce(func(x, y): return x + y)):
		rows.append(1)
	for i in nc:
		var c: Vector2 = (sg[0] as Vector2) + u * d * (float(i) + g.rng_enemy.randf_range(0.42, 0.58)) / float(nc)
		later(e, at.call((c - from).length()), func():
			if _spill_free(_spill_old(), c, 80.0):   # 前一招的余波还在这儿就不叠上去
				_sparks(e, mv, c, a, n, 1, STAY_MAX, 160.0, LINE_LIE, {} if _khan(e) else {"acc": 0.0}, rows))


## 一绺里两排隔多远
func _spark_st(tier: int) -> float:
	return 34.0 if tier >= 2 and not _canon() else 25.0


## 鞭扫：外缘 2–3 绺。鞭梢 0.18 秒到扇的一头、再 0.16 秒扫到另一头（mech_fx._whip_pts），火星按这个先后一绺绺飞出去
## （照原作那版鞭子提前 0.22 秒起手：扫过去时亮起来，停 0.2 秒再飞；飞的时刻两版一样）。
## 躲这招就是往扇外直跑，常常一跑就贴到圈边：会在这条路上扫到他的位置不出（_sparks_meet）
## s = 往哪边扫：1 正手（顺时针），−1 反手
func _sweep_spill(e: Dictionary, ww: Dictionary, s := 1.0) -> void:
	if not spill_on(e):
		return
	var rng: RandomNumberGenerator = g.rng_enemy
	var h: float = float(ww.half)
	var n: int = spill_n(e, 20)
	var hold := func(pa: float) -> float: return 0.18 + 0.16 * (1.0 - pow(1.0 - clampf(0.5 + s * angle_difference(float(ww.ang), pa) / (2.0 * h), 0.0, 1.0), 0.45))
	var cs: Array = spill_arc(e.pos, float(ww.r) - 4.0, float(ww.ang), h, 3, 225.0, 1.0, 42.0, func(p, pa): return _sparks_meet(e.pos, p, float(pa) + s * (PI * 0.5 - 0.5), hold.call(float(pa)), _stay(2.2), s * 0.4))
	var cap: int = STRAND_MAX if _form() else 99
	if _riding(e):   # 颗数多了往长里排：两绺挨得多近就封多长，中间至少空出 75
		for i in cs.size() - 1:
			cap = mini(cap, maxi(12, 3 * int(((cs[i][0] as Vector2).distance_to(cs[i + 1][0]) - 75.0) / 25.0) - 6))
	for i in cs.size():
		_sparks(e, "鞭扫", cs[i][0], float(cs[i][1]) + s * (PI * 0.5 - rng.randf_range(0.4, 0.6)), mini(cap, n / cs.size() + (1 if i < n % cs.size() else 0)), 1, _stay(2.2), rng.randf_range(185.0, 210.0),
			hold.call(float(cs[i][1])), {"turn": s * 0.4, "turn_until": 1.5})
	if _riding(e):   # 外缘那几绺要让开往外跑的队长，常常只放得下一绺：骑着时鞭身扫过的里圈也甩一绺
		for x in spill_arc(e.pos, SWEEP_IN, float(ww.ang), h, 1, 225.0, 1.0, 42.0, func(p, pa): return _sparks_meet(e.pos, p, float(pa) + s * (PI * 0.5 - 0.5), hold.call(float(pa)), STAY_MAX, s * 0.4)):
			_sparks(e, "鞭扫", x[0], float(x[1]) + s * (PI * 0.5 - rng.randf_range(0.4, 0.6)), 12, 1, STAY_MAX, rng.randf_range(185.0, 210.0), hold.call(float(x[1])), {"turn": s * 0.4, "turn_until": 1.5})


## 一绺火星从 p 朝 a 甩出去（按 SPARK 减速，头 1.5 秒每秒转 turn），在场 stay 秒里会不会扫到从 c 往外直跑的队长（到了圈边就顺着圈边滑）。站着不动的不管：SPILL_REACT 保证来得及躲
func _sparks_meet(c: Vector2, p: Vector2, a: float, hold: float, stay: float, turn: float) -> bool:
	var rd: Vector2 = (g.ppos - c).normalized()
	var run: Vector2 = g.ppos
	var v := 197.0
	for k in int(stay * 5.0):   # 0.2 秒一步
		var t: float = 0.2 * float(k + 1)
		run += rd * 36.0   # 每秒 180
		if not spill_in(run, 50.0):
			run = g.zone_next_c + (run - g.zone_next_c).limit_length(g.zone_next_r - 50.0)
		if t > hold:
			a += turn * 0.2 if t - hold < 1.5 else 0.0
			v = maxf(float(SPARK.vmin), v + float(SPARK.acc) * 0.2)
			p += Vector2.from_angle(a) * v * 0.2
		var ax: Vector2 = Vector2.from_angle(a) * (95.0 + 25.0 * t)   # 按最长最宽的一绺（20 颗）算，绺越飞越长
		if Geometry2D.get_closest_point_to_segment(run, p - ax, p + ax).distance_to(run) < 75.0:
			return true
	return false


## 鞭梢：鞭子收回来，S 形落点上的火星顺着回收的方向甩。落点相隔 71–95，一绺 11–14 颗长约 160：从场内最远的落点起每隔 3 个出一绺，绺间空 ≥80；
## 鞭子 640 长，远端常在圈外：32 颗全摊在场内的那几绺上（一绺最多 14 颗，再长就接上了）。pts = 8 个落点（最后一个贴着哈兰，不出），返回每处几颗
func _tip_counts(e: Dictionary, pts: Array) -> Array:
	var ks: Array = []
	for k in 7:
		if (ks.is_empty() or k - int(ks[-1]) >= 3) and spill_in(pts[k], 48.0):
			ks.append(k)
	var out: Array = [0, 0, 0, 0, 0, 0, 0, 0]
	var n: int = spill_n(e, 32)
	for i in ks.size():
		out[ks[i]] = mini(14, n / ks.size() + (1 if i < n % ks.size() else 0))
	return out


func _tip_spill(e: Dictionary, p: Vector2, ang: float, n: int) -> void:
	if not spill_on(e) or (_riding(e) and not _spill_free(_spill_old(), p, 80.0)):   # 骑着招接得紧：前一招的余波还在这儿就不叠上去
		return
	var tk: Vector2 = (e.pos as Vector2) - p
	var da: float = angle_difference(tk.angle(), ang)
	var need: float = asin(minf(1.0, 125.0 / maxf(125.0, tk.length())))
	if absf(da) < need:   # 回收的方向冲着哈兰：偏开一点，从他身边过，不糊在他身上
		ang = tk.angle() + (need if da >= 0.0 else -need)
	_sparks(e, "鞭梢", p, ang, n, 1, _stay(1.8), g.rng_enemy.randf_range(165.0, 190.0), SPILL_HOLD)


## 可汗冲阵：只有最外两骑往外侧甩火星（中间三条马缝是路，不出），一骑 n 颗、分 1–3 绺。骑影 1600 px/秒跑过，火星在马蹄经过时起，顺着跑的方向往外甩。
## s = 外侧（+1 = 线的 orthogonal() 那边）
func _ride_spill(e: Dictionary, ww: Dictionary, s: float, n: int) -> void:
	if spill_on(e):
		_flank(e, "可汗冲阵", ww, s, n, 1600.0, 0.1)


## 天途：V 字最外两翼的片影往外侧甩（主线和四翼之间是路，不出）。它们蹲到结算才起跑，全速 1100
func _sky_spill(e: Dictionary, ww: Dictionary, s: float, n: int) -> void:
	if spill_on(e):
		_flank(e, "天途", ww, s, n, 1100.0, -0.08)


## 沿着骑影跑的线往外侧甩火星：n 颗分 1–3 绺；run = 骑影跑多快，lead = 比马蹄早多久起
func _flank(e: Dictionary, mv: String, ww: Dictionary, s: float, n: int, run: float, lead: float) -> void:
	var rng: RandomNumberGenerator = g.rng_enemy
	var a: float = float(ww.ang)
	var u := Vector2.from_angle(a)
	var p0: Vector2 = ww.pos
	var nv: Vector2 = u.orthogonal() * s * 40.0
	var sg: Array = spill_seg(p0 + nv, p0 + nv + u * float(ww.len))
	if sg.is_empty() or n <= 0:
		return
	var ln: float = (sg[0] as Vector2).distance_to(sg[1])
	var nc := 1
	var cap: int = STRAND_MAX if _form() else n
	for k in [3, 2]:
		if ln / float(k) * 0.8 >= float(_strand(e, mini(cap, (n + k - 1) / k)).size()) * _spark_st(1) + 84.0:   # 0.8：两绺都往中间偏时的最小间隔
			nc = k
			break
	for i in nc:
		var c: Vector2 = (sg[0] as Vector2) + u * ln * (float(i) + rng.randf_range(0.4, 0.6)) / float(nc)
		var at: float = a - s * rng.randf_range(0.5, 0.7)
		var v: float = rng.randf_range(180.0, 205.0)
		var cnt: int = mini(cap, n / nc + (1 if i < n % nc else 0))
		later(e, maxf(0.0, (c - p0).dot(u) / run - lead), func(): _sparks(e, mv, c, at, cnt, 1, _stay(2.2), v, SPILL_HOLD, {"turn": s * 0.3, "turn_until": 1.4}))


## 最外两骑各分几颗：共 32，按各自跑在场内的长度分（靠边的那骑场内可能只有一小截）
func _ride_counts(e: Dictionary, a: float, ps: Array) -> Array:
	var ls: Array = ps.map(func(p):
		var sg: Array = spill_seg(p, (p as Vector2) + Vector2.from_angle(a) * 1280.0)
		return 0.0 if sg.is_empty() else (sg[0] as Vector2).distance_to(sg[1]))
	var n: int = spill_n(e, 32)
	return ls.map(func(l): return mini(n * 5 / 8, roundi(float(n) * float(l) / maxf(1.0, float(ls[0]) + float(ls[1])))))


## 征服 / 敕令：大圈落下，圈外缘 4 簇，共 32 颗。哈兰的火星绕着圈切向甩，一绺接一绺（放不下就少几绺，一绺最多 16 颗）；
## 路加的时砂排成竖着的沙漏（两头宽、腰上单颗），停半拍，再从外往里一颗颗放
func _ult_spill(e: Dictionary, w: Dictionary) -> void:
	if not spill_on(e):
		return
	var rng: RandomNumberGenerator = g.rng_enemy
	var c: Vector2 = w.pos
	var n: int = spill_n(e, 32)
	var sd: float = _mate_side(e, w)
	if not _khan(e):
		for x in (_glass_ring(e, c, float(w.r), n) if is_nan(sd) else _glass_ring(e, c, float(w.r), n, [2, 2, 2, 2, 2, 2], 17, sd)):
			for k in (x[1] as Array).size():
				spill(e, "敕令", x[1][k], float(x[0]), 158.0, 2, _stay(2.4), {"hold": _glass_hold((x[1] as Array).size(), k)})
		return
	var cs: Array = spill_arc(c, float(w.r), (center(e) - c).angle(), PI, 4, 275.0, g.combat.GROUND_Y) if is_nan(sd) else []
	var sw: float = 1.0 if rng.randf() < 0.5 else -1.0
	if not is_nan(sd):   # 切着圈甩、还在拐弯：起点往回挪一点，整条路都留在自己这半边
		for k in 2:
			cs = _two_ends(c, float(w.r), sd - sw * 0.26, 0.7, 0.87)
			if cs.size() == 2:
				break
			sw = -sw   # 有一头正对着队长：反着甩
	for i in cs.size():
		_sparks(e, "征服", cs[i][0], float(cs[i][1]) + sw * rng.randf_range(0.95, 1.15), mini(spill_n(e, 16, STRAND_MAX + 2), n / cs.size() + (1 if i < n % cs.size() else 0)), 2, _stay(2.4), rng.randf_range(185.0, 210.0),
			SPILL_HOLD + 0.1 * float(i if sw > 0.0 else cs.size() - 1 - i), {"turn": sw * 0.35, "turn_until": 1.5})


## 二幕双大招：两个圈几乎叠在一起、同一刻落下，红的、金的都绕整圈摆就混成一片。分两半，各占一头。
## 返回自己那半边朝哪（NAN = 不是双大招，整圈都能摆）。先按两个圈心连线分；哪半边出了场地、挤着别的弹，就转着找两边都摆得开的
func _mate_side(e: Dictionary, w: Dictionary) -> float:
	var m = mate_of(e)
	var u = e.get("ult")
	if not _form() or m == null or not (u is Dictionary) or not (m.get("ult") is Dictionary) or str(u.mode) != "mate" or str(m.ult.mode) != "mate":
		return NAN
	if not u.has("side"):   # 先落下的那位定，另一位照着来
		var w2: Dictionary = m.ult.w
		var d: Vector2 = (w.pos as Vector2) - (w2.pos as Vector2)
		var a0: float = d.angle() if d.length() > 40.0 else (g.ppos - (w.pos as Vector2)).angle() + PI * 0.5
		var old: PackedVector2Array = _spill_old()
		var room := func(q: Dictionary, a: float) -> int:
			var k := 0
			for i in 13:
				var b: float = a + MATE_HALF * (float(i) / 6.0 - 1.0)
				var p: Vector2 = (q.pos as Vector2) + Vector2(cos(b), sin(b) * g.combat.GROUND_Y) * float(q.r)
				k += int(spill_in(p, 80.0) and _spill_free(old, p, 120.0))
			return k
		var best := -INF
		for k in [0, 1, -1, 2, -2, 3, -3, 4, -4, 5, -5, 6]:
			var a: float = a0 + PI / 6.0 * float(k)
			var s: float = float(mini(room.call(w, a), room.call(w2, a + PI))) - 0.4 * absf(float(k))
			if s > best:
				best = s
				u["side"] = a
			if best >= 12.0:
				break   # 两边都宽敞，不用再找
		m.ult["side"] = float(u.side) + PI
	return u.side


## 半圈上一头挑一处：从 mid 往两边各转 lo–hi（弧度）。哪头放不下就少一处
func _two_ends(c: Vector2, r: float, mid: float, lo: float, hi: float, edge := 42.0) -> Array:
	var out: Array = []
	for s in [-1.0, 1.0]:
		out += spill_arc(c, r, mid + s * (lo + hi) * 0.5, (hi - lo) * 0.5, 1, 0.0, g.combat.GROUND_Y, edge)
	return out


func _ult_name(e: Dictionary) -> String:
	return ("决胜·" if e.get("decisive", false) else "") + ("征服" if _khan(e) else "敕令")


## 决胜大招蓄力那四秒多：圈心先烧起来（路加是沙先漫出来），一批两小簇从圈心往外爬，不朝队长。圈落下那一刻一起炸掉，换成从圈沿往里塌的那批。
## 三幕的拖圈大招圈锁定以后也漫，只有 3 批
func _brew_spill(e: Dictionary, w: Dictionary) -> void:
	if not spill_on(e) or w.done:
		return
	var rng: RandomNumberGenerator = g.rng_enemy
	var c: Vector2 = w.pos
	var mv: String = _ult_name(e)
	var stay: float = minf(2.6, float(w.dur) - float(w.t) + 0.05)
	var n: int = spill_n(e, 5, 10)
	var left: int = 3 if e.get("decisive", false) else 2
	for at in ([80.0] if _khan(e) and left < 3 else [80.0, 150.0, 220.0]):   # 圈心那一圈还让前一批占着，就从外面一圈的地缝里起；三幕的哈兰一批两绺，圈心放得下
		for a in spill_dirs(c, 0.0, PI, left, 1.6, at, 70.0):
			var ed: Vector2 = c + Vector2.from_angle(float(a)) * at
			if Geometry2D.get_closest_point_to_segment(e.pos, ed, ed + Vector2.from_angle(float(a)) * 200.0).distance_to(e.pos) < 75.0:
				continue   # 会从他自己身上漫过去的不出：弹压在本体上看不清
			left -= 1
			if _khan(e):
				# 朝一边斜着旋出去，和他别的火星一个甩法：直直往外的话，几批合起来像一朵放射的花
				if not w.has("brew_s"):
					w["brew_s"] = 1.0 if rng.randf() < 0.5 else -1.0
				var bs: float = float(w.brew_s)
				_sparks(e, mv, c + Vector2.from_angle(float(a)) * at, float(a) + bs * rng.randf_range(0.6, 0.85), n, 1, stay, BREW_V, 0.3, {"acc": 0.0, "vmin": 60.0, "turn": -bs * 0.12, "turn_until": 1.6})
			else:   # 一撮松散的沙堆，整撮朝外淌、外边那排先动。不照钟点排：几批接起来会连成一圈放射线
				var u := Vector2.from_angle(float(a))
				var o: Vector2 = c + u * at
				var ps: Array = spill_clump(o - u * SPILL_STEP, u.orthogonal(), u, n, 3)
				for k in n:   # 1.3：沙粒宽 18，原来的间距会叠上
					spill(e, mv, o + ((ps[k] as Vector2) - o) * 1.3, float(a) + rng.randf_range(-0.12, 0.12), BREW_V * rng.randf_range(0.9, 1.1), 1, stay, {"hold": 0.3 + 0.04 * float(n - 1 - k)})
		if left <= 0:
			break


## 决胜开打那一下：坐骑前蹄（狮子前爪）砸地，底下的火炭、沙刨出去往外滚。两只前蹄一先一后（KICK_2），先三绺、后两绺，后两绺从先前空着的地方出去；长短、远近、往哪边偏都不一样。
## 倒下时场上的弹全清了，头一招还要起手，头 3 秒本来是空的；血不补以后决胜中位只有十来秒，这 3 秒空着，整段就还没有三幕密（docs/448 §10.10）。
## 背着它往外跑的队长不会被追上（_sparks_meet）：火炭往两边偏，按偏多偏少两头都算。正上方不出，会压在本体上
func _land_spill(e: Dictionary, more := false) -> void:
	if not spill_on(e):
		return
	var rng: RandomNumberGenerator = g.rng_enemy
	var c: Vector2 = _soles(e)
	var r: float = 175.0 if more else 135.0
	var k: float = 0.4 if _khan(e) else 0.0
	var meet := func(p, pa): return _sparks_meet(c, p, float(pa) + k, KICK_T, STAY_MAX, 0.0) or (k > 0.0 and _sparks_meet(c, p, float(pa) - k, KICK_T, STAY_MAX, 0.0))
	for x in spill_arc(c, r, PI * 0.5, PI - 0.6, 2 if more else 3, 200.0, 1.0, 42.0, meet):
		var a: float = x[1]
		var n0: int = g.ebullets.size()
		if _khan(e):
			_sparks(e, "落地", (x[0] as Vector2) + Vector2.from_angle(a) * rng.randf_range(-12.0, 24.0), a + (1.0 if rng.randf() < 0.5 else -1.0) * rng.randf_range(0.2, 0.55),
				spill_n(e, 4, STRAND_MAX) + rng.randi_range(-2, 2), 1, STAY_MAX, rng.randf_range(175.0, 205.0), KICK_T)
		else:
			_sand_heap(e, "落地", c, a, spill_n(e, 4, HEAP_MAX) - rng.randi_range(0, 3), 1, STAY_MAX, r - 38.0 + rng.randf_range(-12.0, 24.0))
		_kick(c, n0)
	if not more:
		later(e, KICK_2, func(): _land_spill(e, true))


## 第 n0 颗起的弹改成从 c（蹄爪底下）刨出来：KICK_T 秒里冲到原来摆的地方，越冲越慢，正好接上原来的快慢和方向。整段都是真走，画在哪儿就打在哪儿
func _kick(c: Vector2, n0: int) -> void:
	for i in range(n0, g.ebullets.size()):
		var b: Dictionary = g.ebullets[i]
		var q: Vector2 = b.pos
		var v1: float = (b.v0 as Vector2).length()
		var at: float = q.distance_to(c)
		var s: Vector2 = c + (q - c) / maxf(1.0, at) * minf(0.25 * at, at - 1.1 * v1 * KICK_T)
		for j in 4:   # 队长贴着坐骑站：往外挪一截再起
			if s.distance_to(g.ppos) >= SPILL_NEAR:
				break
			s = s.lerp(q, 0.3)
		var d: Vector2 = q - s
		var v0: float = maxf(40.0, 2.0 * d.length() / KICK_T - v1)
		var w: float = (v0 + 2.0 * v1) / (3.0 * (v0 + v1))   # 一路匀速转弯、匀减速时，走过的那条弦偏在转角的这个比例上
		var da: float = angle_difference(d.angle(), (b.v0 as Vector2).angle()) / (1.0 - w)
		b.pos = s
		b.v0 = Vector2.from_angle((b.v0 as Vector2).angle() - da) * v0
		b.hold = 0.001   # 不写 0：出弹那一刻的白十字只给没有起手的弹
		b["grow"] = 0.24   # 边冲边长大，刚出来那几帧不挤成一坨
		b["acc"] = (v1 - v0) / KICK_T
		b["vmin"] = minf(v0, v1)
		b["vmax"] = maxf(v0, v1)
		b["turn"] = da / KICK_T
		b["turn_until"] = KICK_T


## 决胜·征服 / 决胜·敕令：圈半径 440，外面没地方飞，弹从圈沿往圆心塌。人刚走出圈，余波都朝里去；想趁他露破绽回身打他，得从弹缝里钻进去。
## 哈兰的火星一绺绺斜着卷进来；路加的时砂排成竖着的沙漏，停半拍，从里往外一颗颗往圆心漏。
## 圈落在场边时圈沿大半在场外，6 簇放不下：剩下的等头一拨塌进去、过 DROP_2ND 秒再塌第二拨。left = 第二拨有几颗
func _final_spill(e: Dictionary, w: Dictionary, left := 0) -> void:
	if not spill_on(e):
		return
	var rng: RandomNumberGenerator = g.rng_enemy
	var c: Vector2 = w.pos
	var r: float = float(w.r) - 24.0
	var n: int = left if left > 0 else spill_n(e, 44)
	var rest: int = n
	if not _khan(e):
		for x in _glass_ring(e, c, r, n, [6, 6, 5, 5, 4, 4, 3, 3, 2, 2], 13):
			var m: int = (x[1] as Array).size()
			rest -= m
			for k in m:
				spill(e, "决胜·敕令", x[1][k], float(x[0]) + PI, 160.0, 2, 2.6, {"hold": _glass_hold(m, k, true)})
	else:
		var cs: Array = spill_arc(c, r, (center(e) - c).angle(), PI, 6, 290.0, g.combat.GROUND_Y)
		var sw: float = 1.0 if rng.randf() < 0.5 else -1.0
		for i in cs.size():
			var m: int = mini(13, n / cs.size() + (1 if i < n % cs.size() else 0))
			rest -= m
			_sparks(e, "决胜·征服", cs[i][0], float(cs[i][1]) + PI + sw * rng.randf_range(0.5, 0.7), m, 2, 2.6, rng.randf_range(190.0, 215.0),
				SPILL_HOLD + 0.1 * float(i if sw > 0.0 else cs.size() - 1 - i), {"turn": -sw * 0.3, "turn_until": 1.8})
	if left <= 0 and rest >= 8:
		later(e, DROP_2ND[0 if _khan(e) else 1], func(): _final_spill(e, w, rest))


## 敕令的几簇沙漏摆哪：4 簇放不下就 3 簇、2 簇，颗数不减、每簇变大，簇心也跟着隔开（一簇 8 颗隔 230，每多 1 颗加 16）。
## 簇朝着圈心那头是收拢的，光看簇心不准：按每颗的位置量，两簇最近的两颗够 SPILL_CLEAR 才用；几种都不够就按 4 簇出，放得下几簇算几簇，每簇封顶 8 颗（隔 230 只放得开 8 颗，倍率开大也不加）；换形态开着时 11 颗，一样宽、多一排：8 颗是 3-1-1-3，看着是「工」字，11 颗是 3-2-1-2-3。
## tries = 依次试几簇，cap = 每簇最多几颗。side 不是 NAN = 只摆在朝那边的半圈上，一头一簇。返回 [[朝向, 各颗的位置（从外往里）], …]
func _glass_ring(e: Dictionary, c: Vector2, r: float, n: int, tries := [4, 4, 3, 3, 3, 2, 2, 2], cap := 99, side := NAN) -> Array:
	var ina: float = (center(e) - c).angle() if is_nan(side) else side
	for nc in tries:   # 簇心是随机挑的，一次没挑好再挑
		var cs: Array = _two_ends(c, r, side, 0.9, MATE_HALF, 80.0) if not is_nan(side) else spill_arc(c, r, ina, PI, nc, 230.0 + 16.0 * maxf(0.0, minf(float(cap), float(n) / float(nc)) - 8.0), g.combat.GROUND_Y, 80.0)
		if cs.size() < nc:
			continue
		var out: Array = range(nc).map(func(i): return [cs[i][1], _glass_spots(cs[i][0], float(cs[i][1]), mini(cap, n / nc + (1 if i < n % nc else 0)))])
		if _glass_clear(out):
			return out
	return spill_arc(c, r, ina, PI if is_nan(side) else MATE_HALF, 4, 230.0, g.combat.GROUND_Y, 80.0).map(func(x): return [x[1], _glass_spots(x[0], float(x[1]), mini(11 if _form() else 8, spill_n(e, 8)))])


func _glass_clear(cl: Array) -> bool:
	for i in cl.size():
		for j in i:
			for p in cl[i][1]:
				if not _spill_free(PackedVector2Array(cl[j][1]), p, SPILL_CLEAR):
					return false
	return true


## 一簇 n 颗沙漏各颗在哪：以 p 为心、朝 a 竖着排，从外往里
func _glass_spots(p: Vector2, a: float, n: int) -> Array:
	var gp: Vector2 = Vector2(29, 31) if _canon() else Vector2(36, 40)   # 排距、列距：跟着弹体大小走
	var d := Vector2.from_angle(a)
	var rows: Array = _glass_rows(n)
	var out: Array = []
	for r in rows.size():
		for j in int(rows[r]):
			out.append(p + d * (float(rows.size() - 1) * 0.5 - float(r)) * gp.x + d.orthogonal() * (float(j) - float(int(rows[r]) - 1) * 0.5) * gp.y)
	return out


## 沙漏里第 k 颗停多久再走，从外往里（rev = 从里往外）一颗颗走。换形态开着时一排一排走：一颗颗走的话飞起来越拉越长，沙漏又成了「工」字
func _glass_hold(n: int, k: int, rev := false) -> float:
	if not _form():
		return 0.5 + 0.06 * float(n - 1 - k if rev else k)
	var rows: Array = _glass_rows(n)
	var r := 0
	while r < rows.size() - 1 and k >= int(rows[r]):
		k -= int(rows[r])
		r += 1
	return 0.5 + 0.06 * float(rows.size() - 1 - r if rev else r)


const GLASS_HEADS := [[2], [3], [3, 2], [4, 2], [4, 3], [5, 3], [4, 3, 2], [5, 3, 2], [5, 4, 2], [5, 4, 3], [5, 4, 3, 1], [5, 4, 3, 2]]   # 一头怎么排，从外往腰上

## 一簇 n 颗排成沙漏：两头各一排，腰上单颗（8 = 3-1-1-3）。换形态开着时颗数多，照原来的排法腰拖成一长串单颗，看着是「工」字：两头一排排往腰上收，腰只留一两颗（13 = 4-2-1-2-4）
func _glass_rows(n: int) -> Array:
	if n < 4:
		return [n]
	if _form() and n > 4:
		var hd: Array = []
		for h in GLASS_HEADS:
			if 2 * int(h.reduce(func(x, y): return x + y)) <= n:
				hd = h.duplicate()
		var tl: Array = hd.duplicate()
		tl.reverse()
		for i in n - 2 * int(hd.reduce(func(x, y): return x + y)):
			hd.append(1)
		return hd + tl
	var t: int = 2 if n <= 6 else (3 if n <= 9 else (4 if n <= 12 else 5))
	var mid: int = n - 2 * t
	var rows: Array = [t]
	if mid > 4:
		rows.append(2)
	for i in (mid - 4 if mid > 4 else mid):
		rows.append(1)
	if mid > 4:
		rows.append(2)
	rows.append(t)
	return rows


## 路加 = 时砂：以 c 为钟心、朝 a 的一小簇，按钟点位（每格 30°、一圈圈往外）显形，停半拍，再按钟点一颗颗放（外圈先放）；方向往簇心收，不等角散开。
## 离钟心 90 以外按半点排（每格 15°），不然一股散得比落沙的三角还宽；哪一列偏过去会进朝队长的 ±15° 就不偏，不然队长站着次次中。
## r0 = 最里圈的半径，i0 = 前面已经排了几颗（接着往后放）
func _tick_sand(e: Dictionary, mv: String, c: Vector2, a: float, n: int, tier: int, stay: float, r0 := 38.0, i0 := 0, v0 := 155.0) -> void:
	var v: float = g.rng_enemy.randf_range(v0 - 10.0, v0 + 10.0)
	var rings: int = (n + 2) / 3
	var step: float = TAU / (24.0 if r0 > 90.0 else 12.0)
	var da: float = angle_difference(a, (g.ppos - c).angle())
	for i in n:
		var h: float = float(i % 3) - 1.0
		var w: float = h * 0.16
		if absf(da - w) < SPILL_FACE:
			w = 0.0
		spill(e, mv, c + Vector2.from_angle(a + h * step) * (r0 + 24.0 * float(rings - 1 - i / 3)), a + w, v, tier, stay, {"hold": 0.5 + 0.06 * float(i0 + i)})


## 换形态开着时，一撮时砂堆成松散的一小堆：蜂窝格上离堆心最近的 n 格，整堆随便转个角度、每颗再晃一点，堆堆轮廓不一样。
## 按钟点排是三列直线，颗数多了，两三撮凑在一处就是一朵规整的放射花。占的地方和 _tick_sand 一样大，也是外边的先漏、一颗接一颗；关着照旧按钟点排
func _sand_heap(e: Dictionary, mv: String, c: Vector2, a: float, n: int, tier: int, stay: float, r0 := 38.0) -> void:
	if not _form():
		_tick_sand(e, mv, c, a, n, tier, stay, r0)
		return
	var rng: RandomNumberGenerator = g.rng_enemy
	var v: float = rng.randf_range(145.0, 165.0)
	var sh := Vector2(rng.randf_range(-0.5, 0.5), rng.randf_range(-0.5, 0.5))
	var ps: Array = []
	for y in range(-3, 4):
		for x in range(-3, 4):
			ps.append((Vector2(float(x) + (0.5 if y % 2 != 0 else 0.0), float(y) * 0.87) + sh) * SPILL_STEP)
	ps.sort_custom(func(p, q): return p.length_squared() < q.length_squared())
	ps.resize(mini(n, ps.size()))
	var rot: float = rng.randf_range(0.0, TAU)
	ps = ps.map(func(p): return p.rotated(rot) + Vector2(rng.randf_range(-3.0, 3.0), rng.randf_range(-3.0, 3.0)))   # x = 朝外，y = 往侧边
	ps.sort_custom(func(p, q): return p.x > q.x)
	var at: float = r0 + rng.randf_range(30.0, 46.0)
	var da: float = angle_difference(a, (g.ppos - c).angle())
	for i in ps.size():
		var w: float = clampf(ps[i].y / 44.0, -1.0, 1.0) * 0.16 + rng.randf_range(-0.05, 0.05)
		if absf(da - w) < SPILL_FACE:
			w = 0.0
		spill(e, mv, c + (Vector2(at, 0.0) + (ps[i] as Vector2)).rotated(a), a + w, v * rng.randf_range(0.94, 1.06), tier, stay, {"hold": 0.5 + 0.06 * float(i)})


## 王令：每次扑击的尽头两簇时砂；尽头靠圈边时朝场内。两次扑击常常落在一处：第一扑的时砂还占着地方，第二扑的就往外挪一截、或者换到别的方向；
## 都没有空位就少出一簇，不叠上去
func _edict_spill(e: Dictionary, ww: Dictionary) -> void:
	if not spill_on(e):
		return
	var a: float = float(ww.ang)
	var sg: Array = spill_seg(ww.pos, (ww.pos as Vector2) + Vector2.from_angle(a) * float(ww.len))
	if sg.is_empty():
		return
	_two_heaps(e, "王令", sg[1], a, spill_n(e, 12, _heaps(e)))


## 瞬身（三幕、决胜）：p 这一头留下两簇时砂，写法同王令。起点那头朝身后散，落点那头接着往前。
## 骑着时落点那头人和狮子还站在上面（here）：从爪下算起，堆到身子外头，正上方不出，不然三堆圆珠把他整个盖住，大半秒看不见人
func _blink_spill(e: Dictionary, p: Vector2, a: float, here := false) -> void:
	if spill_on(e):
		_two_heaps(e, "瞬身", p, a, spill_n(e, 12, _heaps(e)), here and _riding(e))


## 逆历（三幕）：倒着飞的刻度收回 c 那一圈发射点，收拢了又散开一小把
func _reverse_spill(e: Dictionary, c: Vector2) -> void:
	if spill_on(e):
		_two_heaps(e, "逆历", c, (g.ppos - c).angle() + PI, spill_n(e, 12, _heaps(e)))


## 对决（三幕，旋钮 boss/twin_form）：两件兵器撞开，火星往哈兰那边溅、时砂往路加那边落，先躺着等沙浪过去，再往外散；撞完两位后仰的那一秒半原来场上是空的。
## 冲锋线两侧的缺口是队长躲的地方，那两边不出。x = 相撞处，a = 从那儿朝 e 自己那边
func _duel_spill(e: Dictionary, x: Vector2, a: float) -> void:
	if not spill_on(e):
		return
	var n: int = spill_n(e, 14, 2 * HEAP_MAX)
	if not _khan(e):   # 从它震退停下的地方往两边落，离身子一百来像素：它正杵着剑喘，不能堆在它身上
		var c: Vector2 = e.pos
		var ds: Array = spill_dirs(c, a, 1.45, 2, 1.8, 113.0, 90.0)   # 不用 _two_heaps：它靠圈边时朝场内放，会放进缺口
		for i in ds.size():
			_sand_heap(e, "对决", c, float(ds[i]), n / 2 + (n % 2 if i == 0 else 0), 1, 2.6, 75.0)
		return
	var rng: RandomNumberGenerator = g.rng_enemy
	var sw: float = 1.0 if rng.randf() < 0.5 else -1.0
	var cs: Array = spill_arc(x, 170.0, a, 0.95, 2, 190.0, 1.0, 42.0, func(p, pa): return (p as Vector2).distance_to(e.pos) < 105.0 or _sparks_meet(x, p, float(pa) + sw * 0.38, 0.75, STAY_MAX, sw * 0.2))   # 前半句：让开它震退停下的地方
	for i in cs.size():
		_sparks(e, "对决", cs[i][0], float(cs[i][1]) + sw * rng.randf_range(0.3, 0.45), mini(STRAND_MAX, n / cs.size() + (1 if i < n % cs.size() else 0)), 1, STAY_MAX, rng.randf_range(175.0, 200.0),
			0.7 + 0.1 * float(i), {"turn": sw * 0.2, "turn_until": 1.5})


## 万历（决胜）：时针每跳一格，从刚扫过的扇区后沿（时针来的那边）落下一小簇时砂，往回淌；只挑离队长最近的那区和它下一区，扇区中间空着——那是他站的地方。
## as = 这一跳四个扇区的朝向，c = 盘心
func _myriad_spill(e: Dictionary, c: Vector2, as_: Array) -> void:
	if not spill_on(e):
		return
	var la: float = (g.ppos - c).angle()
	var ld: float = (g.ppos - c).length()
	var by: Array = as_.duplicate()
	by.sort_custom(func(x, y): return absf(angle_difference(la, float(x))) < absf(angle_difference(la, float(y))))
	var n: int = spill_n(e, 12, 2 * HEAP_MAX)
	for i in 2:
		var ed: float = float(by[i]) - TAU / 24.0   # 后沿
		var r: float = clampf(ld - 30.0, 190.0, 430.0)
		if i == 0:   # 他身后这一簇让开他那一圈（里外错开 120）：慢一步、还没跨过后沿的人顺着弧走也钻得过去
			r = clampf(ld + (120.0 if ld < 310.0 else -120.0), 190.0, 430.0)
		var back: float = ed - PI * 0.5
		_sand_heap(e, "万历", c + Vector2.from_angle(ed) * r - Vector2.from_angle(back) * 50.0, back, n / 2 + (n % 2 if i == 0 else 0), 1, 1.8)   # 50：_tick_sand 从钟心外 38 起排，挪回来让这一簇压在后沿上


## 骑着时多一撮：一撮朝前、两撮分在两侧。随机挑三个方向多半挤不下，所以三撮绑在一起转几下找空位，哪一撮没有空位就少哪一撮
func _three_dirs(c: Vector2, a0: float, half: float, at: float, near: float, under := false) -> Array:
	var la: float = (g.ppos - c).angle()
	var old: PackedVector2Array = _spill_old()
	var best: Array = []
	for t in 6:
		var a: float = a0 + g.rng_enemy.randf_range(-half, half)
		var ok: Array = [a, a - g.rng_enemy.randf_range(1.6, 2.0), a + g.rng_enemy.randf_range(1.6, 2.0)].filter(func(x):
			var p: Vector2 = c + Vector2.from_angle(float(x)) * at
			return absf(angle_difference(float(x), la)) >= SPILL_FACE and spill_in(p, 36.0) and _spill_free(old, p, near) and not (under and absf(angle_difference(float(x), -PI * 0.5)) < 0.75))
		if ok.size() > best.size():
			best = ok
		if best.size() > 2:
			break
	return best


## 两撮时砂合起来最多几颗；骑着时三撮
func _heaps(e: Dictionary) -> int:
	return (3 if _riding(e) else 2) * HEAP_MAX


## 一处两簇时砂：以 c 为心（靠圈边的收回来、朝场内），朝 a 附近挑两个方向。under = 坐骑就站在这儿，堆在它身子外头
func _two_heaps(e: Dictionary, mv: String, p: Vector2, a: float, n: int, under := false) -> void:
	var c: Vector2 = g.combat.arena_clamp(_soles(e) if under else p, 70.0)
	var a0: float = a if c.distance_to(center(e)) < 300.0 else (center(e) - c).angle()
	var ds: Array = []
	var r0 := 38.0
	var nh: int = 3 if _riding(e) else 2
	for t in ([[1.3, 38.0, 100.0], [1.3, 86.0, 100.0], [2.6, 38.0, 70.0], [2.6, 86.0, 90.0]] if not under else [[1.3, 86.0, 100.0], [2.6, 86.0, 90.0], [2.6, 86.0, 70.0]]):   # [朝向最多偏多少, 最里圈的半径, 离别的余波至少多远]
		var d2: Array = spill_dirs(c, a0, float(t[0]), 2, 1.6, float(t[1]) + 17.0, float(t[2])) if nh < 3 else _three_dirs(c, a0, float(t[0]) - 0.8, float(t[1]) + 17.0, float(t[2]), under)   # 1.6：一簇左右各占 30°，两簇边上的不贴着
		if d2.size() > ds.size():
			ds = d2
			r0 = t[1]
		if ds.size() >= nh:
			break
	for i in ds.size():
		_sand_heap(e, mv, c, float(ds[i]), n / nh + (1 if i < n % nh else 0), 1, 2.6, r0)


## 沙漏：每次翻转，从腰口往刚落沙的那半边漏两股。两股挨得近，前后错开：一股接在另一股外圈后面、先放；只找到一个朝向就全排成一股
func _glass_spill(e: Dictionary, tri: PackedVector2Array) -> void:
	if not spill_on(e):
		return
	var n: int = spill_n(e, 18, 30)
	var ds: Array = spill_dirs(tri[0], ((tri[1] + tri[2]) * 0.5 - tri[0]).angle(), 0.36, 2, 0.4)
	if ds.is_empty():
		return
	var n1: int = (n + 1) / 2 if ds.size() > 1 else n   # 里面那股
	_tick_sand(e, "沙漏", tri[0], float(ds[0]), n1, 1, 2.6, 38.0, n - n1)
	if ds.size() > 1:
		_tick_sand(e, "沙漏", tri[0], float(ds[1]), n - n1, 1, 2.6, 38.0 + 24.0 * float((n1 + 2) / 3))


## ---- 哈兰的招
## 抽鞭子的画面。照原作那版（旋钮 boss/twin_canon）记在预警上，鞭子提前抽出来，结算那一刻正好扫到（mech_fx._whip_early）；关着照旧结算时才起
func _whip_on(w: Dictionary, kind: String, s := 1.0) -> void:
	if _canon():
		w["whip"] = kind
		if s < 0.0:
			w["whip_s"] = s   # 反手：从另一头扫过来


func _whip_fx(ww: Dictionary, kind: String, p: Vector2, b: float) -> void:
	if not _canon():
		_fx(kind, p, float(ww.ang), b)


## 鞭扫：120°、r260，只伤外缘弧带（内圈 100 安全）
## 骑着：正手扫完接一下反手，重新瞄准；预警 1.1、锁定 0.9 ≥ 从弧带正中往里往外走出去的 (80 + 0) ÷ 105 + 0.1 = 0.86
func _sweep(e: Dictionary, dir: Vector2, _d: float) -> float:
	_swing(e, dir.angle(), "鞭扫", 1.4, 0.3, 1.0)
	return 1.4 + SWEEP_2ND + 1.1 + 0.3 if _riding(e) else 1.6


func _swing(e: Dictionary, a: float, nm: String, dur: float, track: float, s: float) -> void:
	var o := {"track": track, "inner_r": 100.0, "skin": "ice_field", "arena_center": e.pos, "arena_radius": 99999.0}
	if nm == "":
		o["mv"] = "鞭扫"
	var w := w_cone(e, a, PI / 3.0, 260.0, dur, 0.16, nm, o)
	_whip_on(w, "whip", s)
	pose(e, dur)
	w.cb = func(ww):
		_whip_fx(ww, "whip", e.pos, PI / 3.0)
		if spill_x(e) > 0.0:
			_sweep_spill(e, ww, s)
		if nm != "" and _riding(e):
			later(e, SWEEP_2ND, func(): _swing(e, (g.ppos - e.pos).angle(), "", 1.1, 0.2, -s))


## 鞭梢：长鞭直线抽出 640（12-22：620 → 640；半宽 20，预警 0.8、锁定 0.41 ≥ (20 + 12) ÷ 105 + 0.1 = 0.405；四次复核：追踪 0.4 → 0.39），再沿 S 形曲线甩回
## 骑着连抽两下：头一下抽直就收，TIP_2ND 秒后重新瞄准再抽一下，这一下才带 S 形落点（鞭子落地收回要一秒，两下都带就像有两根鞭子）
func _whip_tip(e: Dictionary, _dir: Vector2, _d: float) -> float:
	if not _riding(e):
		_tip_lash(e, "鞭梢")
		return 1.6
	var a: float = _tip_aim(e)
	var w := w_line(e, a, TIP_LEN, 20.0, 0.8, 0.15, "鞭梢", {"track": 0.39})
	_whip_on(w, "snap")
	pose(e, 0.8, "command", {"hold": 0.1, "fx": cos(a)})
	w.cb = func(ww):
		pose(e, TIP_2ND, "command", {"hold": 0.3, "fx": g.ppos.x - e.pos.x})   # 第二下的动作等头一下抽完再起，不然头一下没了
		_line_spill(e, "鞭梢", ww.pos, float(ww.ang), TIP_LEN, func(d): return d / 6000.0, 3)   # 鞭子抽过的那条线上也留火炭
	later(e, TIP_2ND, func(): _tip_lash(e, ""))
	return 2.2


func _tip_aim(e: Dictionary) -> float:
	return (g.ppos + g.pvel.limit_length(150.0) * 0.25 - e.pos).angle()


func _tip_lash(e: Dictionary, nm: String) -> void:
	var a: float = _tip_aim(e)
	var w := w_line(e, a, TIP_LEN, 20.0, 0.8, 0.15, nm, {"track": 0.39} if nm != "" else {"track": 0.39, "mv": "鞭梢"})
	_whip_on(w, "lash")
	if nm != "":
		pose(e, 0.8, _act("command"), {"hold": 0.3, "fx": cos(a)})   # 从头顶往前抽直
	w.cb = func(ww):
		_whip_fx(ww, "lash", e.pos, TIP_LEN)
		var tip: Vector2 = e.pos + Vector2.from_angle(float(ww.ang)) * TIP_LEN
		var nrm: Vector2 = Vector2.from_angle(float(ww.ang)).orthogonal()
		var tc: Array = []
		if spill_x(e) > 0.0:
			tc = _tip_counts(e, range(8).map(func(k): return tip.lerp(e.pos, float(k + 1) / 9.0) + nrm * sin(float(k + 1) / 9.0 * TAU) * 90.0))
		var reel := {"p": e.pos, "a": float(ww.ang), "L": TIP_LEN}   # 只给画面：八个落点画成一条连着的带子（twin_warn._reel）
		for k in 8:
			var u: float = float(k + 1) / 9.0
			var p: Vector2 = tip.lerp(e.pos, u) + nrm * sin(u * TAU) * 90.0
			var ts: float = (e.pos - tip + nrm * TAU * 90.0 * cos(u * TAU)).angle()   # 鞭子在这一点回收的方向（S 形的切线）
			var tn: int = int(tc[k]) if not tc.is_empty() else 0
			later(e, 0.05 * k, func():
				var w2 := w_circle(e, p, 22.0, 0.6, 0.15, "", {"lock": false, "mv": "鞭梢"})
				if _canon():
					w2["reel"] = reel
				if tn > 0:
					w2.cb = func(_w): _tip_spill(e, p, ts, tn))


## 三条马缝那条带子（离中线 137 以内，长 1280）：是队长躲冲阵的路，余波不进（docs/448 §8.1）。ln = {c 中心, a 方向}
func _in_ride(ln: Dictionary, p: Vector2) -> bool:
	var d: Vector2 = (p - (ln.c as Vector2)).rotated(-float(ln.a))
	return absf(d.x) < 640.0 and absf(d.y) < 137.0


## 带子里现在有余波、或者 1 秒预警里会飞进来。only = 只看这一招的：骑着时招接得紧，样样都等就永远轮不到冲阵，只等终局大招那一大批散掉，别的照合招那样起手时让开
func _ride_busy(ln: Dictionary, only := "") -> bool:
	for b in g.ebullets:
		if b.life <= 0.0 or not b.has("spill") or (only != "" and str(b.spill) != only):
			continue
		var wait: float = maxf(0.0, float(b.hold) - float(b.age)) if float(b.hold) > 0.0 else 0.0
		var v: Vector2 = b.v0 if wait > 0.0 else b.vel
		for t in [0.0, 0.25, 0.5, 0.75, 1.0]:
			if float(b.life) > t and _in_ride(ln, (b.pos as Vector2) + v * maxf(0.0, t - wait)):
				return true
	return false


## 起手到骑影跑完，进了马缝的余波按到期散掉
func _tick_ride(e: Dictionary) -> void:
	var ln = e.get("ride_lane")
	if ln is Dictionary:
		if g.t > float(ln.until):
			e.erase("ride_lane")
		else:
			spill_clear(func(b): return _in_ride(ln, b.pos))


## 可汗冲阵：4 骑可汗片影并排冲过场地（每骑半宽 26，全长 1280），骑与骑之间的缝是路。
## 前一招的余波还占着马缝就先不放（返回 −1，pick 换下一招，过后再试）；d = −1：合招「影下冲阵」定好了时刻，照放，缝里的余波起手时散掉
func _cavalry(e: Dictionary, _dir: Vector2, d: float) -> float:
	var a: float = (g.ppos - e.pos).angle()
	var nrm: Vector2 = Vector2.from_angle(a).orthogonal()
	var shift: float = float((int(g.t * 10.0) % 3) - 1) * 40.0
	var lane := {"c": g.ppos + nrm * shift, "a": a}
	if d >= 0.0 and spill_on(e) and _ride_busy(lane, "决胜·征服" if _riding(e) else ""):
		return -1.0
	var first := true
	var lead := -1.0   # 骑兵样张：领头那骑起跑的时刻（起手后多少秒）
	var sn: Array = []
	var fxm = g.mech("fx")
	if spill_x(e) > 0.0:
		sn = _ride_counts(e, a, [-165.0, 165.0].map(func(o): return g.ppos - Vector2.from_angle(a) * 640.0 + nrm * (float(o) + shift)))
	for off in [-165.0, -55.0, 55.0, 165.0]:
		var p: Vector2 = g.ppos - Vector2.from_angle(a) * 640.0 + nrm * (off + shift)
		var w := w_line(e, a, 1280.0, 26.0, 1.0, 0.18, "可汗冲阵" if first else "", {"lock": first, "shake": 2.5, "mv": "可汗冲阵"})   # 结算轻震（docs/429 第 6 项 C2）
		w.pos = p
		var cav: bool = fxm != null and fxm.cav_go(w, roundi((off + 165.0) / 110.0))
		if cav and first:
			lead = float(w.dur) - fxm.cav_lead()   # 骑兵样张（旋钮 boss/khan_cavalry，缺省关）：预警后段起跑，结算时冲到队长跟前；关着照旧结算时出骑影
		w.cb = func(ww):
			if not cav:
				_fx("rider", ww.pos, float(ww.ang), 1280.0)
			if absf(off) > 100.0 and not sn.is_empty():
				_ride_spill(e, ww, signf(off), int(sn[0 if off < 0.0 else 1]))
		if first and spill_x(e) > 0.0:
			lane["until"] = g.t + float(w.dur) + 0.8   # 结算后骑影再跑 0.8 秒
			e["ride_lane"] = lane
		first = false
	pose(e, lead if lead > 0.0 else 1.0, "command" if lead > 0.0 else _act("command"), {"hold": 0.4, "fx": cos(a)})   # 举刀发令，挥下来指着前方那一刻骑兵起跑（用户 12-23）
	return 1.4


## 战意鞭笞：连抽 3 鞭（50°、r220），左右交替，战意越高越快（间隔 0.8 → 0.6）
func _lash3(e: Dictionary, _dir: Vector2, _d: float) -> float:
	var gap: float = lerpf(0.8, 0.6, clampf(float(e.get("fervor", 0)) / 10.0, 0.0, 1.0))
	_quiet_both(e, gap * 2.0 + 0.8 + BG_QUIET)   # 12-22 §19 #3：第 3 鞭甩出扇形弹后 1.5 秒
	for k in 3:
		later(e, gap * k, func():
			var a: float = (g.ppos - e.pos).angle() + (0.4 if k % 2 == 0 else -0.4)
			var w := w_cone(e, a, deg_to_rad(25.0), 220.0, 0.8, 0.14, ("鞭笞" if _canon() else "战意鞭笞") if k == 0 else "", {"lock": k == 0})
			w.dmg = float(w.dmg) * (1.0 + 0.03 * float(e.get("fervor", 0)))   # 12-03 §16.7：补原作战意「攻击 +30%」（每层 +3%，10 层 +30%）
			_whip_on(w, "whip")
			pose(e, 0.8)
			w.cb = func(ww):
				_whip_fx(ww, "whip", e.pos, deg_to_rad(25.0))
				fan(e, e.pos, float(ww.ang), deg_to_rad(25.0), 4, 230.0, 1, 0.08, {"life": 2.5}))   # 12-07：7 → 4
	return 0.8 + gap * 3.0


## 鞭影：两个片影站在哈兰两侧，跟着他同步抽鞭（各 90°、r200）
func _shadow_whip(e: Dictionary, dir: Vector2, _d: float) -> float:
	var a: float = dir.angle()
	var nrm: Vector2 = Vector2.from_angle(a).orthogonal()
	var first := true
	for s in [-1.0, 1.0]:
		var w := w_cone(e, a, PI / 4.0, 200.0, 1.1, 0.16, "鞭影" if first else "", {"lock": first})
		w.follow = false
		w.pos = e.pos + nrm * 110.0 * s
		_whip_on(w, "shade")
		w.cb = func(ww): _whip_fx(ww, "shade", ww.pos, PI / 4.0)
		first = false
	var w0 := w_cone(e, a, PI / 4.0, 200.0, 1.1, 0.16, "", {"lock": false})
	_whip_on(w0, "whip")
	w0.cb = func(ww): _whip_fx(ww, "whip", e.pos, PI / 4.0)
	pose(e, 1.1)
	return 1.4


## 天途（决胜）：哈兰带着片影排成 V 字冲锋（主线半宽 30，0.8 / 0.5），片影向两翼展开
## 骑着：可汗自己策马冲在 V 字尖上，冲到头拨马回身，重新瞄准，整队再冲回来
func _skyway(e: Dictionary, _dir: Vector2, _d: float) -> float:
	_vee(e, "天途")
	return 0.8 + SKY_2ND + 0.8 + 0.9 if _riding(e) else 1.6


func _vee(e: Dictionary, nm: String) -> void:
	var a: float = (g.ppos - e.pos).angle()
	var w0 := w_stab(e, a, 520.0, 30.0, 0.8, 0.20, nm, {"track": 0.3, "fit_len": true} if nm != "" else {"track": 0.3, "fit_len": true, "mv": "天途"})
	var cav := false
	var sn: int = spill_n(e, 32) / 2 if _riding(e) and spill_x(e) > 0.0 else 0
	var fxm = g.mech("fx")
	for s in [-1.0, 1.0]:
		for k in 2:
			var w := w_line(e, a + s * (0.35 + 0.15 * k), 480.0, 24.0, 0.8, 0.14, "", {"lock": false, "mv": "天途"})
			w.pos = e.pos + Vector2.from_angle(a + s * PI * 0.5) * 60.0 * (k + 1)
			if fxm == null or not fxm.cav_go(w, 1 - k if s < 0.0 else 2 + k, 0.0, 1100.0):   # 骑兵样张：蹲在两翼，和可汗同时起跑、并排冲（他步行时约 970 起步，骑着同样 1100）
				w.cb = func(ww): _fx("rider", ww.pos, float(ww.ang), 480.0)
			else:
				cav = true
			if k == 1 and sn > 0:
				var cb0 = w.get("cb")
				w.cb = func(ww):
					if cb0 is Callable:
						cb0.call(ww)
					_sky_spill(e, ww, s, sn)
			if _riding(e) and spill_x(e) > 0.0:   # 四骑亲随跑过的线上也留火炭（里侧两撮，外侧另有往外甩的，只留一撮）：躺一会儿再往前滚，线和线之间还是路
				var cb1 = w.get("cb")
				w.cb = func(ww):
					if cb1 is Callable:
						cb1.call(ww)
					_line_spill(e, "天途", ww.pos, float(ww.ang), 480.0, func(d): return 0.08 + d / 1100.0, 2 - k)
	if _riding(e):
		_gallop(e, w0, func(ww):
			_line_spill(e, "天途", ww.pos, float(ww.ang), 520.0, func(d): return 0.06 + _gal_t(d, float(ww.dash_run)))
			if nm != "":
				later(e, SKY_2ND, func(): _vee(e, "")))
		return
	pose(e, 0.8, "command" if cav else _act("command"), {"hold": 0.5, "fx": cos(a)})   # 举刀，挥平，端着刀和片影一起冲


## 骑着冲出去：一路全速，最后 GAL_BR 才刹住（步行的突刺一出手就在减速，放在马上像在滑）。冲到哪、判定、预警都不变；after = 结算时还要做的
func _gallop(e: Dictionary, w: Dictionary, after := Callable()) -> void:
	var run: float = maxf(0.0, float(w.len) - float(e.r) - GAL_BR)
	w.spd = GAL_V
	w["dash_run"] = run
	w["dash_decel"] = GAL_V * GAL_V / (2.0 * GAL_BR)
	pose(e, float(w.dur), "charge", {"hold": run / GAL_V, "fx": cos(float(w.ang))})
	w.cb = func(ww):
		e["plant_t"] = g.t + run / GAL_V + REIN_T   # 冲着、刹着的时候不另外走路：不然冲过头三十来像素
		var fxm = g.mech("fx")
		if fxm != null:
			fxm.canon.ride.charge(fxm.canon, e, _soles(e), float(ww.ang), GAL_V, run, GAL_BR)
		if after.is_valid():
			after.call(ww)


## 骑着冲，冲到 d 远要多久；run = 前面不减速的那一段
func _gal_t(d: float, run: float) -> float:
	if d <= run:
		return d / GAL_V
	return (run + 2.0 * GAL_BR * (1.0 - sqrt(maxf(0.0, 1.0 - (d - run) / GAL_BR)))) / GAL_V


## ---- 路加的招
## 历盘：短刻度排成刻度盘向外扩（r80 → 660），出口是「时针」那一格，每 0.5 秒跳一格；6 层依次放（每层 5 组 × 2 枚大档，落进两个缺口的组不出，
## 12-03 / 12-07 改过；原写 24 枚、4 圈）
func _dial_ring(e: Dictionary, _dir: Vector2, _d: float) -> float:
	var a0: float = (g.ppos - e.pos).angle()
	e.move_name = "历盘"
	e.move_t = g.t
	mat_snd(e, "历盘")
	_quiet_both(e, 0.5 * 5.0 + 0.5 + BG_QUIET)   # 12-22 §19 #3：第 6 层显形 0.5 秒放出后 1.5 秒（刻度背景和历盘同是刻度，最容易混）
	if _acts():
		pose(e, 0.5, "cast", {"hold": 2.6})   # 第一层飞出去那一刻握拳，六层放完才放下手
	else:
		pose(e, 0.0)
	_fx("flash", e.pos, 0.0, PI)
	var per: int = 3 if _form() and _stage(e) >= 2 else 2   # 三幕、决胜：一组 3 枚；离缺口远一点的组才出，缺口还是那么宽
	var skip: float = TAU / 16.0 if per == 2 else TAU / 12.0
	for k in 6:
		var ga: float = a0 + TAU / 24.0 * k
		var off: float = g.rng_enemy.randf_range(0.2, 0.8) * TAU / 24.0   # 12-03 错位环：每层起始角错开（不对齐上一层）
		var g2: float = ga + g.rng_enemy.randf_range(PI * 0.45, PI * 0.8) * (1.0 if k % 2 == 0 else -1.0)   # 第二个缺口，每层位置不同、不和时针缺口正对
		later(e, 0.5 * k + 0.5, func(): mat_snd(e, "历盘", "hit", true))   # 这一层飞出去
		# 12-03 弹密度：每层 24 枚小弹均匀一圈 → 5 组 × 3 枚大档（组内 1/24 圈，组间空约 2 格），落进两个缺口的组整组不出；
		# 颗数约原来一半，大档补回最终 Boss 线（峰值 ≥260）
		later(e, 0.5 * k, func():
			for c in 5:
				var cm: float = TAU * float(c) / 5.0 + off + (TAU / 20.0 if k % 2 == 1 else 0.0)
				if absf(angle_difference(cm, ga)) < skip or absf(angle_difference(cm, g2)) < skip:
					continue
				for j in per:   # 12-07：每组 3 → 2 枚
					var a: float = cm + TAU / 24.0 * (float(j) - float(per - 1) * 0.5)
					if _canon():   # 历法刻度：一枚枚带刻痕的小日盘；大档圆弹比别的弹大出一截，收一档
						_lion_shot(e, e.pos + Vector2.from_angle(a) * 80.0, a, 160.0, 1, 0.13, {"hold": 0.5, "life": 3.625, "bshape": "dial", "bR": 4.9})
						continue
					_lion_shot(e, e.pos + Vector2.from_angle(a) * 80.0, a, 160.0, 2, 0.13, {"hold": 0.5, "life": 3.625}))   # 12-22 第三步补充（审计 P7 lion）：射程按设计 r80 → 660（160 × 3.625 = 580）；原 4.6（12-07 为补峰值从 3.8 加长）飞到 816，§19 #4 no_extend 后也按寿命散
	if _riding(e):   # 骑着：六层放完，整盘倒着走回来（逆历）
		later(e, BACK_AT, func(): _reverse(e, Vector2.ZERO, 0.0))
		return BACK_AT + 1.2
	return 2.4


## 路加放的弹记下发射点（逆历要倒放）
func _lion_shot(e: Dictionary, pos: Vector2, a: float, spd: float, tier: int, pct: float, o := {}) -> void:
	var n0: int = g.ebullets.size()
	shot(e, pos, a, spd, tier, pct, o)
	if g.ebullets.size() > n0:
		if not e.has("my_shots"):
			e["my_shots"] = []
		e.my_shots.append([g.ebullets[g.ebullets.size() - 1], pos])
		if e.my_shots.size() > 120:
			e.my_shots.pop_front()


## 瞬身：沿直线瞬移 450 穿过队长所在线（12-22：400 → 450；半宽 30），留下下陷的沙痕 2 秒（减速）。
## 方向优先（393 §7.3 / §11.8「穿过队长所在线」= 原作被阻挡时穿过目标）：靠边时落点被场地夹短也不改朝向——R520、路加离队长 300–420 时约 37% 被夹短，
## 平均 426、最短约 236（docs/448 §4 第 14 条）
## 骑着：狮子连扑两次。头一次两只友伴从两侧一起扑（夹着，中间和外侧都留得下人），落地重新瞄准再扑一次，这次只有它自己
func _blink(e: Dictionary, _dir: Vector2, _d: float) -> float:
	if not _riding(e):
		_leap(e, "瞬身")
		return 1.1
	var a: float = (g.ppos - e.pos).angle()
	_leap(e, "瞬身").merge({"then": true})
	var fxm = g.mech("fx")
	for s in [-1.0, 1.0]:
		var w := w_line(e, a + s * 0.4, 420.0, 26.0, 0.8, 0.14, "", {"lock": false, "mv": "瞬身"})
		w.pos = e.pos + Vector2.from_angle(a + s * PI * 0.5) * 70.0
		if fxm == null or not fxm.leo.go(w):
			w.cb = func(ww): _fx("beast", ww.pos, float(ww.ang), 420.0)
	return 0.8 + LEAP_2ND + 0.8 + 0.5


## 扑一次。w.then = 落地后再来一次（骑着的头一次）
func _leap(e: Dictionary, nm: String) -> Dictionary:
	var a: float = (g.ppos - e.pos).angle()
	var from: Vector2 = e.pos
	var w := w_line(e, a, BLINK_LEN, 30.0, 0.8, 0.18, nm, {"track": 0.3} if nm != "" else {"track": 0.3, "mv": "瞬身"})
	pose(e, 0.8, _act("blink_out"), {"fx": cos(a)})
	w.cb = func(ww):
		if _acts():
			pose(e, LEAP_FLY if _riding(e) else 0.0, "blink_in", {"fx": cos(float(ww.ang))})
		if not (_canon() and _acts()):   # 有挺剑前刺那条动作时画面上是一步扑过去（下面 ride.leap），不是一闪
			_fx("flash", from, float(ww.ang), 0.8)
		var to: Vector2 = g.combat.arena_clamp(from + Vector2.from_angle(float(ww.ang)) * BLINK_LEN, 80.0)   # 离圈边 ≥80（12-22 三次复核 M3：原 60）
		if _riding(e) and e.has("trail"):
			e["trail0"] = e.trail   # 头一次的沙痕还没平，另放一处
		e["trail"] = {"a": from, "b": to, "until": g.t + 2.0}
		var s0: Vector2 = _soles(e)
		e.pos = to
		e.hold_pos = to
		if _canon() and _acts() and g.mech("fx") != null:
			var cn = g.mech("fx").canon
			cn.ride.leap(cn, e, s0, _soles(e))
		if spill_x(e) > 0.0 and _form() and _stage(e) >= 2:
			if nm != "":   # 连扑的第二次从头一次的落点起跳，那里已经有两簇了
				_blink_spill(e, from, float(ww.ang) + PI)
			_blink_spill(e, to, float(ww.ang), true)
			_line_spill(e, "瞬身", from, float(ww.ang), from.distance_to(to), func(d): return d / 1500.0)
		if ww.get("then", false):
			later(e, LEAP_2ND, func(): _leap(e, ""))
	return w


## 王令：绕着路加的 2 只王者友伴依次扑向队长（扑击 420、半宽 26）。d = −1：合招「影下冲阵」里用，不出余波（会落进后面冲阵的马缝）
## 骑着：胯下的狮子一声吼，三只依次扑
func _edict(e: Dictionary, _dir: Vector2, d: float) -> float:
	var fxm = g.mech("fx")
	var n: int = 3 if _riding(e) else 2
	for k in n:
		later(e, 0.5 * k, func():
			var src: Vector2 = e.pos + Vector2.from_angle(TAU * k / float(n) + g.t) * (90.0 if _riding(e) else 60.0)
			var w := w_line(e, (g.ppos - src).angle(), 420.0, 26.0, 0.8, 0.14, "王令" if k == 0 else "", {"lock": k == 0, "track": 0.3, "mv": "王令"})
			w.pos = src
			var leap: bool = fxm != null and fxm.leo.go(w)   # 友伴跟着预警扑（旋钮 boss/canon_runners，缺省关）：结算那一刻前爪落地；关着照旧结算时出影子
			w.cb = func(ww):
				if not leap:
					_fx("beast", ww.pos, float(ww.ang), 420.0)
				if d >= 0.0 and spill_x(e) > 0.0:
					_edict_spill(e, ww))
	var early: bool = fxm != null and Bal.v("boss/canon_runners", 0.0) > 0.0   # 剑指出去 = 第一只蹬地那一刻（比结算早 twin_leo.LEAP）
	if _riding(e):
		pose(e, 0.5 if early else 0.8, "cast", {"hold": 1.45 if early else 1.15, "fx": g.ppos.x - e.pos.x})
		return 2.1
	pose(e, 0.5 if early else 0.8, _act("command"), {"hold": 0.95 if early else 0.65, "fx": g.ppos.x - e.pos.x})   # 举剑号令，指出去友伴扑出，第二只扑完才收
	return 1.6


## 瞬身留下的沙痕：2 秒内队长踩在上面（距沙痕线 <30）减速 ×0.7。
## 12-22 docs/448 B13：原来写在日晷 tick 的末尾，日晷删了（12-03 §16.7）以后那段一进来就 return，沙痕只画不减速；拆成独立 tick
func _tick_trail(e: Dictionary) -> void:
	for k in ["trail0", "trail"]:
		var tr = e.get(k)
		if not (tr is Dictionary):
			continue
		if g.t > float(tr.until):
			e.erase(k)
		elif Geometry2D.get_closest_point_to_segment(g.ppos, tr.a, tr.b).distance_to(g.ppos) < 30.0:
			g.combat.slow_leader("lion_trail", 0.3, 0.7)


## 沙漏：以路加为腰，上下两个三角（高 460）：先上半落沙（1.2），沙再流到下半（晚 1.0 秒）
func _hourglass(e: Dictionary, _dir: Vector2, _d: float) -> float:
	var axis: Vector2 = (g.ppos - e.pos).normalized()
	if axis.length() < 0.5:
		axis = Vector2.DOWN
	var waist: Vector2 = e.pos
	var tris: Array = []
	for s in [1.0, -1.0]:
		var tip_c: Vector2 = waist + axis * 460.0 * s
		var nrm: Vector2 = axis.orthogonal() * 230.0
		tris.append(PackedVector2Array([waist, tip_c + nrm, tip_c - nrm]))
	e.move_name = "沙漏"
	e.move_t = g.t
	mat_snd(e, "沙漏")
	e["hourglass"] = {"tris": tris, "t": [g.t + 1.2, g.t + 2.2], "done": [false, false]}
	pose(e, 1.2, _act("cast"), {"hold": 0.9})   # 上半落沙那一刻握拳，举到下半落完
	return 2.4


func _tick_hourglass(e: Dictionary) -> void:
	var hg = e.get("hourglass")
	if not (hg is Dictionary):
		return
	for i in 2:
		if not hg.done[i] and g.t >= float(hg.t[i]):
			hg.done[i] = true
			mat_snd(e, "沙漏", "hit")
			if Geometry2D.is_point_in_polygon(g.ppos, hg.tris[i]):
				hit_now(e, g.ppos, 1.0, 0.14, {"mv": "沙漏"})
			if spill_x(e) > 0.0:
				_glass_spill(e, hg.tris[i])
	if hg.done[1] and g.t > float(hg.t[1]) + 0.3:
		e.erase("hourglass")


## 逆历：场上路加放过的弹全部倒着飞回发射点（0.6 秒闪一下）
func _reverse(e: Dictionary, _dir: Vector2, _d: float) -> float:
	var live: Array = e.get("my_shots", []).filter(func(x): return x[0].life > 0.7)   # 12-22 二次复核 M2：只数 0.6 秒蓄力后还在场的弹（留 0.1 余量；历盘 life 3.625 后晚出手的逆历倒放时会一颗不剩）
	if live.size() < 3:
		return -1.0
	e.move_name = "逆历"
	e.move_t = g.t
	mat_snd(e, "逆历")
	_quiet_both(e, 0.6 + BG_QUIET)   # 12-22 §19 #3：倒放的弹读得出（新刻度不混进来）
	w_self(e, 50.0, 0.6, 0.0, "")
	pose(e, 0.6, _act("cast"), {"hold": 0.3})
	later(e, 0.6, func():
		mat_snd(e, "逆历", "hit")
		_fx("flash", e.pos, 0.0, PI)
		if spill_x(e) > 0.0 and _form():
			var mid := Vector2.ZERO   # 发射点那一圈的圆心；到得最晚的几颗也收回来了才散
			var tm := 0.0
			var cnt := 0
			for x3 in e.get("my_shots", []):
				if x3[0].life > 0.0:
					mid += x3[1]
					cnt += 1
					tm = maxf(tm, (x3[1] as Vector2).distance_to(x3[0].pos) / maxf(140.0, x3[0].vel.length()))
			if cnt > 0:
				later(e, minf(tm, 2.5), func(): _reverse_spill(e, mid / float(cnt)))
		for x2 in e.get("my_shots", []):
			if x2[0].life > 0.0:
				_fx("rewind", x2[0].pos, 0.0, 0.0)
		for x in e.get("my_shots", []):
			var b: Dictionary = x[0]
			if b.life <= 0.0:
				continue
			var back: Vector2 = (x[1] as Vector2) - b.pos
			var sp: float = maxf(140.0, b.vel.length())
			b.vel = back.normalized() * sp
			b.life = back.length() / sp + 0.1
			b["no_extend"] = true   # 12-22 §19 #4：飞回发射点就散（原来到点被场地续飞，穿过发射点接着飞）
		e.my_shots = [])
	return 1.2


## 万历（决胜）：以路加为心分 12 个钟面扇区，每次 4 区（相隔 90°）结算，每 0.8 秒顺时针跳一格，共 6 跳。
## 12-22 docs/448 B14：每跳在结算前 0.8 秒才亮本跳的 4 个扇区（= 上一跳结算时亮下一跳，§11.8「下一跳的扇区提前亮」）；
## 原来 24 个一次建出，第 j 跳和第 j + 3 跳同区叠两层预警，开场约 1.2 秒整盘就亮了。各跳结算时刻、扇区位置（以起手时路加位置为心）都不变
func _myriad(e: Dictionary, _dir: Vector2, _d: float) -> float:
	var a0: float = (g.ppos - e.pos).angle()
	var c0: Vector2 = e.pos
	for j in 6:
		later(e, 0.8 * j, func():
			if _acts():
				pose(e, 0.8, "cast", {"hold": 0.4})   # 手一直举着，跳一格握一下拳
			var as_: Array = []
			for q in 4:
				var a: float = a0 + TAU / 12.0 * j + PI * 0.5 * q + TAU / 24.0
				as_.append(a)
				var w := w_cone(e, a, TAU / 24.0, 660.0, 0.8, 0.12, ("过去与未来" if _canon() else "万历") if j == 0 and q == 0 else "", {"lock": j == 0 and q == 0})
				w.follow = false
				w.pos = c0
				if q == 3 and spill_x(e) > 0.0 and _form():
					w.cb = func(_ww): _myriad_spill(e, c0, as_))
	return (0.4 if _riding(e) else 1.2) + 0.8 * 6   # 骑着：最后一格落完就接下一招


## ---- 双王合招
## 两军：片影和王者友伴从场两侧对冲，交汇线（过队长、半宽 30）一齐结算
func _armies(e: Dictionary) -> void:
	var c: Vector2 = center(e)
	var w := w_line(e, PI * 0.5, 1200.0, 30.0, 1.0, 0.15, "两军", {"lock": false})
	w.pos = Vector2(g.ppos.x, c.y - 600.0)
	e["armies"] = {"x": g.ppos.x, "t0": g.t, "t1": g.t + 1.0}


## 流沙：两王之间连出一条弯曲的沙河（宽 100），在河里被冲向下游（40 px/秒，下游 = 哈兰那端）、每秒 3%
func _sand_river(e: Dictionary, m) -> void:
	if m == null:
		return
	var c := _ctl(e)
	var a: Vector2 = m.pos
	var b: Vector2 = e.pos
	var pts: Array = []
	var nrm: Vector2 = (b - a).orthogonal().normalized()
	var amp: float = minf(90.0, a.distance_to(b) * 0.2) if _form() else 90.0   # 三幕两位多半只隔 240–260，还弯 90 就折成一团，看不出是河
	for k in 9:
		var u: float = float(k) / 8.0
		pts.append(a.lerp(b, u) + nrm * sin(u * PI * 2.0) * amp)
	c.river = {"pts": pts, "t0": g.t + 1.0, "until": g.t + 7.0, "tick": 0.0, "amp": amp}
	e.move_name = "流沙"
	e.move_t = g.t
	mat_snd(e, "流沙")
	later(e, 1.0, func(): mat_snd(e, "流沙", "hit"))   # 河开始流
	for p in pts:
		w_circle(e, p, 50.0, 1.0, 0.0, "", {"lock": false, "mv": "流沙"})


func _tick_river(e: Dictionary, c: Dictionary, dt: float) -> void:
	var rv: Dictionary = c.river
	if rv.is_empty() or g.t < float(rv.t0) or g.t > float(rv.until):
		return
	var pts: Array = rv.pts
	for k in pts.size() - 1:
		var q: Vector2 = Geometry2D.get_closest_point_to_segment(g.ppos, pts[k], pts[k + 1])
		if q.distance_to(g.ppos) < 50.0:
			g.ppos += ((pts[k + 1] as Vector2) - (pts[k] as Vector2)).normalized() * 40.0 * dt
			rv.tick = float(rv.tick) - dt
			if rv.tick <= 0.0:
				rv.tick = 0.5
				hit_now(e, g.ppos, 1.0, 0.015, {"mv": "流沙"})
			break


## 对决（三幕合招，每 12 秒）：交汇点 = 起手时队长位置；两王闪到两侧各 460（圈边留 30，R520 场地里近边那位常被拉近，最少离交汇点 90）停 1.2 秒，相向冲锋（约 900 px/秒），
## 相撞处炸开沙浪（外扩 200 px/秒到 r380，缺口 2 个开在冲锋线垂直方向）；撞完两王后仰 1.5 秒，受伤总倍率约 ×1.82
## （= 平时 GUARD × vuln 1.3 ÷ GUARD × 破绽 break_mult 1.4，和 GUARD 取多少无关；12-22 第三步补充改正注释，原来只写 ×1.3）。
## 12-22 借刀加成（§13.4）：相撞那一刻交汇点落在征服 / 敕令圈里（任一王的大招圈，还在蓄力或刚砸下），后仰延长到 3.5 秒。
## 注：B12（导演起招前查两王空闲）后对决只在两王都没有大招圈时起手、对决硬直里也起不了大招，这一支实战走不到（docs/448 §4 双王项，等用户 / 协调人定）
func _duel(e: Dictionary, m) -> void:
	var x: Vector2 = g.combat.arena_clamp(g.ppos, 120.0)
	var a: float = (e.pos - m.pos).angle()
	var cl: bool = _form()   # 换形态开着：起手式 → 蹬出去对砍 → 真的各自被震退一段（docs/448 §10.12）；伤害、弹都不变，方向和地方见 _duel_spot
	# 两侧站位豁免「Boss 离圈边 ≥80」（docs/38 §1.7），只留 30（第三轮复核 fixes:F1，协调人定）：R520 场地留 80 时站位离圆心最多 440 < 460，
	# 每次对决都至少有一位被拉近（最近离交汇点 40）、冲锋线最多被夹弯约 50°，开场约 1% 会压在队长身上；留 30 时分别是 90、33°、约 0.5%。
	# 贴边只在 1.2 秒站位里：duel_lock 期间每帧写回 hold_pos（在 boss_ai 夹 80 之后，不会跳），冲锋后落在交汇点两侧各 30。其余站位和瞬身照旧留 80
	var pk: Vector2 = g.combat.arena_clamp(x + Vector2.from_angle(a) * 460.0, 30.0)
	var pl: Vector2 = g.combat.arena_clamp(x - Vector2.from_angle(a) * 460.0, 30.0)
	if cl:
		var sp: Array = _duel_spot(e, m, x, a)
		x = sp[0]
		a = sp[1]
		pk = sp[2]
		pl = sp[3]
	var fx0 = g.mech("fx") if _canon() else null
	var s0: Array = [_soles(e), _soles(m)]
	if fx0 != null and not cl:   # 只画：位置是直接跳过去的，画面上跑过去、冲过来（twin_ride.gd）
		fx0.canon.ride.go(e, pk)
		fx0.canon.ride.go(m, pl)
	e.pos = pk
	e.hold_pos = pk
	m.pos = pl
	m.hold_pos = pl
	e.duel_lock = g.t + 1.2 + DUEL_LEAN - 0.3
	m.duel_lock = g.t + 1.2 + DUEL_LEAN - 0.3
	e.move_name = "对决"
	e.move_t = g.t
	_quiet_both(e, 1.2 + BG_QUIET)   # 12-22 §19 #3：沙浪弹放出后 1.5 秒
	var w1 := w_line(e, (x - pk).angle(), pk.distance_to(x) + 10.0 if cl else 470.0, 40.0, 1.2, 0.20, "对决", {"lock": true})
	w1.pos = pk
	var w2 := w_line(m, (x - pl).angle(), pl.distance_to(x) + 10.0 if cl else 470.0, 40.0, 1.2, 0.20, "", {"lock": true, "mv": "对决"})
	w2.pos = pl
	var va := Vector2.from_angle(a)
	var ze: Vector2 = g.combat.arena_clamp(x + _clash_at(e, va, 1), 80.0) if cl else x + va * 30.0   # 撞完停在哪
	var zm: Vector2 = g.combat.arena_clamp(x + _clash_at(m, -va, 1), 80.0) if cl else x - va * 30.0
	if fx0 != null and cl:
		var xf: Vector2 = x + _soles(e) - (e.pos as Vector2)
		for q in [[e, s0[0], va, ze, m], [m, s0[1], -va, zm, e]]:
			var k: Dictionary = q[0]
			fx0.canon.duel.stand(k, q[1], _soles(k), xf, xf + _clash_at(k, q[2], 0), (q[3] as Vector2) + _soles(k) - (k.pos as Vector2), g.t + 1.2, g.t + 1.7, q[4], is_same(k, e))
	elif fx0 != null:
		fx0.canon.ride.meet(e, w1, x, true)
		fx0.canon.ride.meet(m, w2, x, false)
	if cl:   # 压低身子蓄着，1.2 秒那一刻两把兵器交上；交上以后已经是破绽了，动作接着放完（brk）
		e["intro_duel"] = true   # 只有演示里会碰上：开场那一套还没演完
		m["intro_duel"] = true
		pose(e, 1.2, "clash", {"hold": 0.1, "fx": -va.x, "brk": true})
		pose(m, 1.2, "clash", {"hold": 0.1, "fx": va.x, "brk": true})
	elif _acts():   # 两边都举起兵器，对冲那一刻挥平
		pose(e, 1.2, "command", {"hold": 0.3, "fx": x.x - pk.x})
		pose(m, 1.2, "command", {"hold": 0.3, "fx": x.x - pl.x})
	var gaps: Array = [a + PI * 0.5, a - PI * 0.5]
	w_circle(e, x, 380.0, 1.2, 0.0, "", {"lock": false, "gaps": gaps, "gap_half": 0.3, "mv": "对决"})
	later(e, 1.2, func():
		e.pos = ze
		m.pos = zm
		e.hold_pos = e.pos
		m.hold_pos = m.pos
		g.vfx.shake_screen(0.3)
		# 12-03 弹密度：两层 56 枚小弹 → 10 组 × 3 枚（共 30，约一半，不带 small），快慢组交替（200 / 165），落进两个缺口的组整组不出
		for c in 10:
			var cm: float = TAU * float(c) / 10.0 + a + TAU / 20.0
			if gaps.any(func(ga): return absf(angle_difference(cm, float(ga))) < GAP + 0.15):
				continue
			for j in 2:   # 12-07：每组 3 → 2 枚
				shot(m if _canon() and c % 2 == 1 else e, x, cm + 0.07 * (float(j) - 0.5), 200.0 if c % 2 == 0 else 165.0, 2, 0.15, {"life": 1.9 if c % 2 == 0 else 2.3, "grow": 0.3})   # grow：都从相撞那一点出来，边飞边长大，不叠成一坨
		if _form():
			_duel_spill(e, x, a)
			_duel_spill(m, x, a + PI)
		var lean: float = DUEL_LEAN_ULT if _in_ult(x, [e, m]) else DUEL_LEAN
		e.duel_lock = maxf(float(e.duel_lock), g.t + lean - 0.3)
		m.duel_lock = maxf(float(m.duel_lock), g.t + lean - 0.3)
		vuln(e, lean, 1.3 / _guard())
		vuln(m, lean, 1.3 / _guard())
		g.combat.start_break(e, lean)
		g.combat.start_break(m, lean)
		if cl:   # 兵器弹开 → 人往后仰着滑出去 → 杵着兵器喘到破绽结束
			later(e, 0.15, func():
				for q in [[e, -va.x], [m, va.x]]:
					if not q[0].dead and _posing(q[0], "clash"):
						pose(q[0], 0.0, "reel", {"hold": lean - 0.57, "fx": q[1], "brk": true})))


## 换形态开着时对决在哪儿撞、朝哪个方向、两位从哪儿起步：[交汇点, 方向, e 的站位, m 的站位]。方向取两位现在的连线，最多斜 DUEL_TILT；
## 离圈边太近就顺着冲锋线往里挪，到两位撞完都退得开为止。不挪的话靠边那位被圈边夹回来，反倒往对手那边滑（队长随便站也有四分之一会这样）。
## 站位也沿着线缩短，不往圆心夹：两条预警是一条直线，都画到交兵的地方为止，人冲到哪预警就到哪。
## 原来方向随两位站的地方，竖着冲时一位在屏幕顶外、一位在底外（电脑上四成多、手机上六成多），起手式看不见
func _duel_spot(e: Dictionary, m: Dictionary, x: Vector2, a: float) -> Array:
	var v := Vector2.from_angle(a)
	if absf(v.x) < cos(DUEL_TILT):
		v = Vector2((1.0 if v.x >= 0.0 else -1.0) * cos(DUEL_TILT), signf(v.y) * sin(DUEL_TILT))
	for i in 20:
		var ze: Vector2 = x + _clash_at(e, v, 1)
		var zm: Vector2 = x + _clash_at(m, -v, 1)
		var oe: float = ze.distance_to(g.combat.arena_clamp(ze, 80.0))
		var om: float = zm.distance_to(g.combat.arena_clamp(zm, 80.0))
		if maxf(oe, om) < 0.5:
			break
		x += v * (-8.0 if oe > om else 8.0)
	var at: Array = [v, -v].map(func(d):
		var r := 460.0
		while r > 120.0 and ((x + d * r).distance_to(g.combat.arena_clamp(x + d * r, 30.0)) > 0.5 or absf(x.x + d.x * r - g.ppos.x) > DUEL_VIEW):
			r -= 10.0
		return x + d * r)
	return [x, v.angle(), at[0], at[1]]


## 对冲时离交汇点的偏移：v = 它在哪一边，i = 0 兵器交上时 / 1 震退以后
func _clash_at(e: Dictionary, v: Vector2, i: int) -> Vector2:
	return Vector2(v.x, v.y * 0.5) * float(CLASH[_nm(e)][i])


## 点 p 在 ks 里任一王的征服 / 敕令圈（e.ult.w，蓄力中或刚砸下 0.3 秒内）里
func _in_ult(p: Vector2, ks: Array) -> bool:
	for k in ks:
		var u = k.get("ult")
		if u is Dictionary and g.combat.ground_d(p, u.w.pos as Vector2) < float(u.w.r):   # 12-22 第三步补充 B20：按地面椭圆判（同画面和队长判定），原来欧氏距离
			return true
	return false


func draw(e: Dictionary, cv) -> void:
	var fxm = g.mech("fx")
	if fxm != null:
		fxm.final_draw(e)   # 营地旗 / 刻度石、沙河、沙痕、日晷、沙漏、两军（docs/401 §18）
		return
	var c := _ctl(e)
	if _khan(e):
		var cp: Vector2 = center(e)
		cv.draw_rect(Rect2(cp + Vector2(-CAMP_DX - 6, -40), Vector2(12, 40)), Color(0.6, 0.15, 0.12, 0.9))   # 马鬃旗
		cv.draw_rect(Rect2(cp + Vector2(CAMP_DX - 10, -20), Vector2(20, 20)), Color(0.95, 0.8, 0.35, 0.9))   # 刻度石
		var rv: Dictionary = c.river
		if not rv.is_empty() and g.t <= float(rv.until):
			cv.draw_polyline(PackedVector2Array(rv.pts), Color(0.85, 0.75, 0.5, 0.45), 100.0)
		if not c.fall.is_empty():
			cv.draw_circle(c.fall.pos, 24.0, Color(0.75, 0.68, 0.52, 0.85))   # 倒下那位跪在原地（沙色）
			cv.draw_arc(c.fall.pos, 60.0, 0.0, TAU, 24, Color(0.9, 0.85, 0.7, 0.35), 2.0)
	if e.get("role", "") != "" and str(e.role) in ["attack", "close", "field", "solo"]:
		cv.draw_arc(e.pos, float(e.r) + 8.0, 0.0, TAU, 24, col(e), 2.0)
	var hg = e.get("hourglass")
	if hg is Dictionary:
		for i in 2:
			if not hg.done[i]:
				cv.draw_colored_polygon(hg.tris[i], Color(0.95, 0.8, 0.4, 0.18 if i == 0 else 0.1))
	var tr = e.get("trail")
	if tr is Dictionary:
		cv.draw_line(tr.a, tr.b, Color(0.6, 0.5, 0.3, 0.5), 40.0)
	var ar = e.get("armies")
	if ar is Dictionary and g.t < float(ar.t1) + 0.3:
		var k: float = clampf((g.t - float(ar.t0)) / 1.0, 0.0, 1.0)
		var cp2: Vector2 = center(e)
		for i in 6:
			var y: float = cp2.y - 300.0 + 120.0 * i
			cv.draw_circle(Vector2(lerpf(cp2.x - 600.0, float(ar.x), k), y), 14.0, Color(0.6, 0.15, 0.12, 0.8))
			cv.draw_circle(Vector2(lerpf(cp2.x + 600.0, float(ar.x), k), y), 14.0, Color(0.95, 0.8, 0.35, 0.8))


## 机器人主轴（借刀，§15.4 A）：谁在蓄大招（圈跟着队长慢慢走），就跑到另一个王身后（圈会被拖过他），锁定前离开圈；
## 12-22 docs/448 D2：被晕（break_t）或脆弱（vuln_until）的王优先打——近战贴身 90、远程约 210（原来机器人回到 g.bosses 第一只，被晕的不是它就打不到窗口）
func axis_do(e: Dictionary, p: Vector2) -> Vector2:
	for b in g.bosses:
		if b.dead or not (str(b.type) in ["khan", "lion"]):
			continue
		if float(b.get("break_t", 0.0)) > 0.0 or float(b.get("vuln_until", 0.0)) > g.t:
			var melee: bool = g.ch != null and str(g.ch.cls) in ["近卫", "重装", "先锋", "特种"]
			var dv: Vector2 = (p - (b.pos as Vector2))
			var want: float = (90.0 if melee else 210.0) + float(b.get("r", 30.0))
			return go_to(p, (b.pos as Vector2) + (dv.normalized() if dv.length() > 1.0 else Vector2.DOWN) * want, 24.0)
	var u = e.get("ult")
	if not (u is Dictionary) or str(u.mode) != "drag":
		return Vector2.INF
	var m = mate_of(e)
	if m == null:
		return Vector2.INF
	var w: Dictionary = u.w
	var left: float = float(u.dur) - (g.t - float(u.t0))
	if left > float(u.get("lock", ULT_LOCK)) + 0.2:
		var beyond: Vector2 = m.pos + ((m.pos as Vector2) - (w.pos as Vector2)).normalized() * 120.0
		return go_to(p, beyond, 20.0)
	return _bot_leave(p, w)


## 圈锁定后往外走；已经出圈（多留 40）就交回平常走位接着打（锁定有 2.5 秒，不用一路跑到落地）
func _bot_leave(p: Vector2, w: Dictionary) -> Vector2:
	if g.combat.ground_d(p, w.pos) > float(w.r) + 40.0:
		return Vector2.INF
	return (p - (w.pos as Vector2)).normalized()


## 不理主轴：蓄力时贴着施放者（圈拖在施放者身边，砸不到另一个王）
func axis_ignore(e: Dictionary, p: Vector2) -> Vector2:
	var u = e.get("ult")
	if not (u is Dictionary) or str(u.mode) != "drag":
		return Vector2.INF
	var left: float = float(u.dur) - (g.t - float(u.t0))
	if left > float(u.get("lock", ULT_LOCK)) + 0.2:
		return go_to(p, e.pos, 60.0)
	return _bot_leave(p, u.w)


## 机器人危险区：瞬身沙痕（12-22 docs/448 B13 补）、沙漏落沙三角、流沙河道
func bot_hazard(e: Dictionary, q: Vector2, pad: float) -> bool:
	for k in ["trail0", "trail"]:
		var tr = e.get(k)
		if tr is Dictionary and g.t <= float(tr.until) and Geometry2D.get_closest_point_to_segment(q, tr.a, tr.b).distance_to(q) < 30.0 + pad:
			return true
	var hg = e.get("hourglass")
	if hg is Dictionary:
		for i in 2:
			if not hg.done[i] and Geometry2D.is_point_in_polygon(q, hg.tris[i]):
				return true
	var c = g.get_meta("twin_ctl") if g.has_meta("twin_ctl") else null   # 只读，不像 _ctl 那样会新建
	var rv = c.get("river", {}) if c is Dictionary else {}
	if rv is Dictionary and not rv.is_empty() and g.t <= float(rv.until):
		var pts: Array = rv.pts
		for k in pts.size() - 1:
			if Geometry2D.get_closest_point_to_segment(q, pts[k], pts[k + 1]).distance_to(q) < 50.0 + pad * 0.5:
				return true
	return false


## 成组弹的组心方向（12-03 弹密度）：n 个随机方向，两两 ≥ gap，且不朝队长（±GAP）
func _cluster_dirs(e: Dictionary, n: int, gap: float) -> Array:
	var out: Array = []
	var pa: float = (g.ppos - e.pos).angle()
	for t in 30:
		if out.size() >= n:
			break
		var a: float = g.rng_enemy.randf() * TAU
		if absf(angle_difference(a, pa)) < GAP + 0.15:
			continue
		if out.all(func(b): return absf(angle_difference(a, float(b))) >= gap):
			out.append(a)
	return out


## 螺旋（12-03 协调人审 v3：金星环正圆 → 螺旋）：n 枚，第 i 枚晚 i × step 秒、角度 a0 + i × 2π / n（发射时刻错开，飞出去就是一条旋臂）；
## 朝队长那一格空着（同原来 ring 的缺口）
## 一整圈摆 of 枚，只放前 n 枚：n < of 时是半截旋臂，枚和枚的间距不变
func _spiral(e: Dictionary, n: int, spd: float, pct: float, a0: float, step: float, o: Dictionary, of: int) -> void:
	for i in n:
		var a: float = a0 + TAU * float(i) / float(of)
		later(e, step * float(i), func():
			if absf(angle_difference(a, (g.ppos - e.pos).angle())) < GAP:
				return
			shot(e, e.pos, a, spd, 1, pct, o))


## 12-22 §19 #4（docs/393 §19、docs/448 §3）：双王的弹一律按招里写的寿命散掉——结局场地冻结后 shot_pool._arena_fly 会把快到寿命的弹续飞到场边，满屏残弹糊掉图案。
## 背景沙粒 / 刻度（sami_boss.ambient、step 里的刻度圈）、ring / fan 都走这里
## 照原作改的画面里（用户 12-25「弹会不会有点太大了」）：不出大档，弹体都画到约 21 px（干员头宽的一半），贴着判定（直径 16 / 20）
func shot(e: Dictionary, pos: Vector2, ang: float, spd: float, tier: int, pct: float, o := {}) -> void:
	var o2: Dictionary = o.duplicate()
	o2["no_extend"] = true
	if _canon():
		tier = mini(tier, 1)
		o2.merge({"bshape": "cinder", "bR": 4.0 if tier > 0 else 3.5} if _khan(e) else {"bshape": "sand_o", "bR": 4.5 if tier > 0 else 3.5})
		o2["calm"] = true   # 白沙地上一颗弹一盏灯，显成一个个浅色圆盘，看着比弹大一倍（docs/453 §3）
	super(e, pos, ang, spd, tier, pct, o2)
