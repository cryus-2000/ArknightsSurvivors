extends RefCounted
## 界面 · 弹窗面板与选卡（state CHOICE）：弹窗框架（面板节点、布局、背景、标题、按钮）、升级 / 藏品 / 招募 / 事件的卡片绘制与入场动画、
## 事件插画与底栏。商店界面（screens/shop_screen.gd）也用这里的面板框架与按钮。界面层约定（docs/39 §3）。2026-09-26 从 game.gd 拆出。

const D = preload("res://scripts/data.gd")
const UI = preload("res://scripts/ui.gd")
const PlayKeys = preload("res://scripts/core/play_keys.gd")   # 局内键名按当前绑定（可改键）
const Loc = preload("res://scripts/core/loc.gd")   # 本地化（docs/276 §10）
const A = preload("res://scripts/art.gd")
const Character = preload("res://scripts/characters/character.gd")
const Affects = preload("res://scripts/run/affects.gd")
const Bond = preload("res://scripts/run/link_bond.gd")   # 招募卡羁绊标签（docs/217）
const CardMotion = preload("res://scripts/screens/card_motion.gd")   # 各种面板的入场动效分派（docs/62 第一批）
const NodeIcons = preload("res://scripts/screens/node_icons.gd")
const ThemePack = preload("res://scripts/core/theme_pack.gd")   # 节点卡图标（docs/154）
const NodeCardsUI = preload("res://scripts/screens/node_cards_ui.gd")   # 翻节点卡卡面与演出（docs/154）
const UM = preload("res://scripts/ui_motion.gd")
const Bal = preload("res://scripts/core/balance.gd")
const HudSquad = preload("res://scripts/screens/hud_squad.gd")   # 选中余光飞向编队卡：用它的排法常量

const Game = preload("res://scripts/game.gd")   # 带类型：g.xxx 能推断类型，成员名拼错在加载时就报错
var g: Game
var _bb_cache := {}   # 干员待机帧并集区（界面立绘统一按脚底对齐用），按帧条名缓存
var motion: CardMotion          # 选卡 / 商人 / 事件面板的入场动效（按种类分派，screens/card_motion.gd）
var panel_band: ColorRect      # 选卡 / 商人 / 事件背后的灰阶压暗带（ui_band.gdshader）
var panel_sub_text := ""       # 面板标题下的一行说明（事件：剧情一句）
var ev_bars_h := 0.0           # 事件选项条的总高度（选项条按说明行数加高，提示文字跟在后面）
var serif: Font:               # 事件标题用的衬线粗体（fonts/serif.ttf，缺失时退回 UI 字体）；日 / 韩文换成界面字体
	get:
		return UI.title_font(serif, g.font)
## 事件（C 版式，原作「不期而遇」）：左边撕纸边灰阶墨色插画——画面里唯一的彩色物件是「不期而遇」节点图标（docs/154，原为海嗣祭坛）；
const EV_HINT_ROOM := 30.0   # 事件选项滚动区底边到面板底边：留给「点击选项…」提示一行
## 下方事件名（衬线粗体）+ 剧情一句；右边竖排选项条在 panel_col（套在 panel_scroll 里，放不下时竖向滚动）。插画的随机形状按事件名缓存
var ev_art := {}
var ink_tex: GradientTexture2D
## 事件插画（docs/156，Codex 母稿 art/archive/incoming_1028/event_cg_1026 离线缩成运行时用图）：按事件 id 打开面板时才 load，
## 换成别的面板 / 面板关掉就放掉引用（显存随之释放）。桌面读 art/event_cg/hi（1120×1000，2× 插画框），网页读 web（560×500）
var ev_cg: Texture2D = null
var ev_cg_key := ""
## 选卡卡片（A3，仿原作「选择支援」）：炭灰卡 + 左上节点标签条（英文分类 + 中文）+ 右上序号 + 图标光环 + 名称 + 说明 +
## 作用对象标签（影响当前编队里的哪些干员，run/affects.gd）+ 底部操作条。悬停 / 焦点：青色细边与外晕，标签条与操作条变青
const CARD_W := 272.0
const CARD_H := 382.0
const CARDS_TOP := 190.0       # 卡片顶边；标题从它上方 92 处开始，底边（572）不压到底栏的技能图标
## 手机（触屏，界面层放大后逻辑约 1044×481，手机端 UI 优化 r2）：卡片顶边 80（标题压在顶栏上，压暗带遮住），
## 卡片高按剩余高度算（≤ 382），不画底部提示；事件选项列顶边 70、左右各留 24
const CARDS_TOP_PHONE := 80.0
## 事件页（11-08 用户 iPhone「事件页的排版不能跟电脑端一样吗？」）：触屏不再用另一套手机版式（顶部一行小图 + 整屏宽选项条），
## 和桌面同一版式——左边插画 + 底部事件名 / 剧情，右边竖排选项条。桌面坐标里这块是 EV_DW × EV_DH 的设计框（中线 x = EV_CX，
## 顶边 y = EV_DY0：插画 120–620、选项列 196 起、底边留一行提示），触屏把整框按安全区等比缩放后居中（ev_frame，只缩不放）；
## 选项条按设计尺寸 596×100 起（触屏热区不另缩），说明字号触屏大一档（EV_DESC_TOUCH，再乘 ui/phone_font_mult）
const EV_DW := 1224.0
const EV_DH := 540.0
const EV_CX := 600.0
const EV_DY0 := 110.0
const EV_COL_TOP := 196.0
## 手机界面逻辑尺寸约 1071×495（ui_k 1.265），设计框缩到 0.75–0.87：说明 17 起（× 1.18 × k ≈ 15 界面像素，docs/37 手机正文下限）
const EV_HUD_TOP := 56.0   # 触屏设计框顶边至少让出顶栏这一条（界面坐标）
const EV_DESC_TOUCH := [17, 16, 15]
const EV_SUB_TOUCH := [17, 16, 15]
## 中文电脑端界面放大到 100% 以上（网页缺省 110%）：面板比 1280×720 小，按 1280×720 排的事件 / 选卡 / 商店右边出屏、下面压着指挥台。
## 这时整页等比缩进顶栏和指挥台之间（squeezed / stage_fit，做法同触屏的 ev_frame；docs/276 §16.7）
const STAGE_TOP := 92.0    # 顶栏中间最低一行（难度档小字）字底约 90
const STAGE_BOT := 109.0   # 从画面底边量：指挥台最高的是队长头上的等级牌，顶边离画面底 107.5（hud_v3._leader）
const STAGE_SIDE := 12.0   # 左右至少留出
## 各页都收到 498 高：1280×720 的窗口、界面 110% 时空地是 498.9 个屏幕像素，正好一比一，1 像素的边线和小字才画得全（stage_fit）
const EV_STAGE := Rect2(12, 120, 1196, 498)   # 事件页要放进去的一块（设计坐标，中线 EV_CX）：插画连撕纸边，右边标题小字到第 4 条选项
const EV_STAGE_COL := 176.0   # 这时选项列顶边上移 20，4 条选项和插画底边对齐
const HEAD_STAGE := 77.0   # 选卡标题块到卡片顶边（原 92，header 里标题上移 4、说明行上移 9）；小标的字顶在标题块顶边下方 3
const STAGE_SNAP := 1.03
const STAGE_NUDGE := Vector2(0.02, 0.02)


## 手机横屏（Cfg.phone_ui）三选一整排卡片的缩放：卡片按原排版画，整排（panel_box）等比缩到 CARD_SCALE_PHONE；
## 图标、名字、说明、「影响」标签、选择条、卡间距一起按比例缩。标题 + 卡片整块在画面里上下居中。
## 10-26 用户 iPhone 实机「挤得太满」（Safari 横屏可视区约 2.18:1，长说明把卡撑到快顶满）：手机上卡片只写一句核心效果（brief()，
## 不再按最长说明加高），字从 24 号起、最小 19（× 0.9 ≈ 17 界面像素），整排放大到 0.9；完整说明点卡片右上「详情」再看（detail_i）。
## 「界面大小」照常生效（整层再乘）；平板 / 16:9 触屏 / 电脑不缩、照旧写完整说明
## 11-08 用户 iPhone Toy 实测「所有卡片都小一点」（界面大小 110% 后卡片压到底栏）：0.9 → 0.82，三选一 / 藏品 / 招募同收一档
const CARD_SCALE_PHONE := 0.82
## 11-06 用户「卡牌上的文字也重新排版一下大小」：原来 24 起，UI.fs 放大后封顶 24，和名字（24）一样大，10-30 定的
## 「名字 24 > 选择 19 > 说明 17 > 标签 14」被打破。改成 15 起（× 1.18 ≈ 18、最小 13 ≈ 15），同一排取都放得下的最大一档（_even_brief_phone）
const BRIEF_SIZES_PHONE := [15, 14, 13]
## 手机：正在看完整说明的那张卡（-1 = 没有）；点「详情」开 / 关，换一批卡、选中时清掉
var detail_i := -1
## 选中再确定（11-20 B站玩家反馈：电脑端选升级卡时按攻击键常随手选中一张）：凡是一点就生效的选项（升级 / 藏品 / 招募 / 婉拒 / 事件 /
## 翻节点卡 / 商人货品）都分两步——第一次点卡、按数字键或方向键只选中（卡片高亮、底部操作条变「确定」），再点同一张、点「确定」
## 或按确认键（Enter / 手柄 Ⓐ）才生效；面板弹出后 CONFIRM_LOCK 秒内不接受确定。攻击 / 技能键不选不确定（game.gd _pick_key_blocked）。
## 入口统一走 choose(i) / confirm_key()（选卡与商人共用）；批跑 / 机器人直接调 progression.pick / shop_sys.buy，不受影响。
## 开关 ui/pick_confirm：12-28 起为 0 = 点一下就生效（用户「点击两次才确认…第一下没有任何反馈」），误触由 _tap_ok 挡；1 = 上面说的选中再确定
const CONFIRM_LOCK := 0.3
var sel_i := -1          # 已选中、等确定的那一项（-1 = 还没选）
var sel_t0 := -10.0      # 面板弹出（或商人开张 / 刷新）的界面时刻：之后 CONFIRM_LOCK 秒内不确定
## 选中余光（10-26 用户「优化动效」：以前一选卡片就凭空消失）：选中那一刻记下这张卡的屏幕矩形，
## 面板照旧马上关、游戏马上继续，HUD 上画 PICK_GLOW 秒「整卡缩成光点飞向编队卡 / 藏品栏」（11-01 docs/215 D1；原为原位外扩青框）。几个矩形 + 圆，手机 30 帧无负担
const PICK_GLOW := 0.3
var picked_r := Rect2()
var picked_t := -10.0
var picked_to := "op:"   # 余光飞向：「op:<干员 id>」（空 id = 队长）/「relic」
const HEADER_H := 80.0         # 标题块（英文小标 + 大标题 + 说明行）到卡片顶边的高度
## 三档布局参数（docs/126 C6）：下标 = Cfg.ui_form()（0 桌面 / 1 触屏 / 2 手机横屏）。正文只读 lay()，不再各自判断平台。
## touch：触屏版式（事件条横跨整屏、卡片紧凑排版、面板压暗带从顶到底）；phone：手机横屏（整排缩 card_scale、按说明加高、上下居中）；
## cards_top：卡片顶边；title_up：标题块在卡片顶边上方多少；ev_col_top：事件选项列顶边；ev_title_dy / ev_hint_fs：事件右侧标题下移、提示字号
const LAY := [
	{"touch": false, "phone": false, "card_scale": 1.0, "cards_top": CARDS_TOP, "title_up": 92.0, "ev_col_top": 196.0, "ev_title_dy": 0.0, "ev_hint_fs": 12},
	{"touch": true, "phone": false, "card_scale": 1.0, "cards_top": CARDS_TOP_PHONE, "title_up": 76.0, "ev_col_top": 196.0, "ev_title_dy": 0.0, "ev_hint_fs": 14},
	{"touch": true, "phone": true, "card_scale": CARD_SCALE_PHONE, "cards_top": CARDS_TOP_PHONE, "title_up": 76.0, "ev_col_top": 196.0, "ev_title_dy": 0.0, "ev_hint_fs": 14},
]


static var _re_op: RegEx

func lay() -> Dictionary:
	return LAY[Cfg.ui_form()]


## 中文电脑端、界面放大到 100% 以上：整页要缩（STAGE_*）。界面 100% 时 ui_k 是 1，恒为 false，画面不变；外文另有排法（Loc.on()），触屏走 ev_frame / shop_screen.frame
func squeezed() -> bool:
	return Cfg.ui_k > 1.0 and Cfg.ui_form() == 0 and not Loc.on()


## 把 100% 排版里的一块 box（设计坐标，中线 cx）缩进顶栏和指挥台之间：设计坐标 d 画到面板上是 o + k * d，k ≤ 1。
## 横向中线对齐；高度够就留在原处，不够才往上挪。
## 画到屏幕上是 k × ui_k 倍：不到 1 倍时 1 像素的线会整条落空，所以各页都收到放得下 1 倍；只比 1 倍多一点（STAGE_SNAP 以内）就取正好 1 倍，不多画一列像素。
## 正好 1 倍时边线的两侧落在半个像素上，取整往哪边走全看浮点误差（线会丢，也会画成两列）：画的东西一律偏 STAGE_NUDGE（底图在这里加，卡片和按键在画法开头调 nudge_draw）
func stage_fit(box: Rect2, cx: float) -> Dictionary:
	var vs: Vector2 = g.panel.size
	var bot: float = vs.y - STAGE_BOT
	var k: float = minf(1.0, minf((bot - STAGE_TOP) / box.size.y, (vs.x / 2.0 - STAGE_SIDE) / maxf(cx - box.position.x, box.end.x - cx)))
	var one: float = 1.0 / Cfg.ui_k
	if k > one and k < one * STAGE_SNAP:
		k = one
	var top: float = maxf(STAGE_TOP, minf(box.position.y, bot - k * box.size.y))
	return {"k": k, "o": Vector2(vs.x / 2.0 - k * cx, top - k * box.position.y) + STAGE_NUDGE}


func nudge() -> Vector2:
	return STAGE_NUDGE if squeezed() else Vector2.ZERO


## 卡片、按键的画法开头调一次。加在画布的变换上：控件自己的位置引擎会取整，画法里的坐标也常自己取整，加在那两处都会被抹掉
func nudge_draw(ci: CanvasItem) -> void:
	if squeezed():
		ci.draw_set_transform(STAGE_NUDGE)


## 手机横屏卡片内边距（用户 10-13「卡片和字体之间可以留点空隙」，设计像素，整排再缩 0.8）：
## 左右 PAD_X_PHONE 26（卡宽 272 的 9.6%，缩放后约 21 UI 像素；原 20）；名字基线 162、说明从 186 起（原 160 / 176，名字与说明间多留 10）；
## 「影响 / 特性」标签行中线在卡底上方 66（原 53，原来下沿贴着选择条）；选择条左右内缩 20、底边离卡底 16。
## 说明区 = 卡高 − DESC_PAD_PHONE：186 起，到标签行顶边（卡底上方约 77）再留 20
## 10-30 用户「字体不符合设计理念，重新设计字号和间距」：手机卡字号四级（实际像素，UI.fs 放大后）——
##   名字 24（唯一的最大字）> 选择 19 > 说明 17 > 标签 / 流派 14；说明固定行高（字体自身约 1.5 倍），不再为塞下或撑满改行距。
##   名字 / 说明各上移 2–4、说明区多 8（标签行与选择条不动）：17 号四行放得下
const PAD_X_PHONE := 26.0
const NAME_Y_PHONE := 174.0   # 11-06 用户「名字贴着图标，和下面的空行不太协调」：原 160，图标外圈刻度画到 138，名字字顶正好贴上
const DESC_Y_PHONE := 194.0   # 11-06：随名字下移（原 182）
const CHIP_UP_PHONE := 66.0
const DESC_PAD_PHONE := 287.0   # 11-06：说明起点下移 12，说明区底边不变（原 275）
const BTN_FS_PHONE := 16      # 选择（× phone_font_mult 1.18 ≈ 19）
const CHIP_FS_PHONE := 12     # 流派 / 影响标签（≈ 14）
const DESC_SIZES_PHONE := [15, 14, 13]   # 同上（11-06：原 20 起，放大后同名字一样大）
## 电脑卡片说明（11-01 docs/211 D12）：14 起、最小 13（docs/37 桌面正文 ≥ 13）；说明区往下用到「影响」标签行上方（标准 244 起 / 紧凑 198 起，标签行顶约 318）
const DESC_SIZES_DESK := [14, 13]
const DESC_H_DESK := 72.0
const DESC_H_DESK_C := 116.0
const DESC_UP_MAX := 24.0   # 电脑卡说明贴标签行时，图标 / 名字 / 说明整体最多上移多少（draw 里的 up）
## 手机招募卡的整段简介（10-30 用户「手机版本的字体需要缩小点」）：单独一档，不用一句话的 24–19；
## 写的是放大前的字号（UI.fs 乘 ui/phone_font_mult 1.18）：17 号，整组放不下降 15、再 14；行距固定（RECRUIT_GAPS_PHONE 只一档）
const RECRUIT_SIZES_PHONE := [15, 14, 13]   # 11-01 docs/211 D11：最小一档 13（× 1.18 ≈ 15，docs/37 手机正文下限），用户 10-30「小一点」仍只比原来大一档
const RECRUIT_GAPS_PHONE := [0.0]
## 本次三选一的卡片高（未缩放的设计像素）：手机横屏按最长说明加高，0 = 用 card_h()
var row_h := 0.0
## 一排卡片按张数自适应宽度（用户 10-13 截图：5 选 1 藏品最右一张出框）。视口按 1280×720 拉伸（canvas_items + expand），
## 16:9 桌面逻辑宽恒为 1280，272 × 5 + 36 × 4 = 1504 放不下。可用宽 = 面板宽 − 两侧 ROW_MARGIN − 手机安全区（再除以手机 0.8 缩放），
## 放不下时依次：间距 36 → 最小 ROW_SEP_MIN；卡宽 272 → 最小 CARD_W_MIN；还放不下（6 张以上）整排再等比缩 row_k。3 / 4 张不变
const ROW_MARGIN := 32.0
const ROW_SEP := 36.0
const ROW_SEP_MIN := 16.0
const CARD_W_MIN := 220.0
var card_w := CARD_W           # 本次卡宽（设计像素）
var row_sep := ROW_SEP         # 本次卡间距（设计像素）
var row_k := 1.0               # 本次整排额外缩放（≤ 1）
var page_k := 1.0              # squeezed：标题 + 卡片 + 卡下几行整页的缩放，设计坐标 d 的高度画到 page_y + page_k * d；别的时候 1 / 0
var page_y := 0.0
var page_under := 0.0          # 卡片下面还要排多高（_under_h）


func card_scale() -> float:
	return float(lay().card_scale) * page_k


## 按张数和可用宽度定 card_w / row_sep / row_k（n = 0：事件 / 商店，复位）；squeezed 时连整页的缩放一起定
func fit_row(n: int) -> void:
	page_k = 1.0
	page_y = 0.0
	page_under = 0.0
	_fit_row(n)
	if n <= 0 or not squeezed():
		return
	page_under = _under_h()
	var y0: float = CARDS_TOP - HEAD_STAGE + 3.0
	for q in 60:   # 页缩小了横向就宽裕，row_k 跟着变大，页又要再缩一点：来回算到不动为止（整排按宽度缩的时候要二三十次）
		var F := stage_fit(Rect2(-1.0, y0, 2.0, CARDS_TOP - y0 + CARD_H * row_k + page_under), 0.0)
		var still: bool = absf(F.k - page_k) < 0.0002
		page_k = F.k
		page_y = F.o.y
		_fit_row(n)
		if still:
			break


## 卡片下面还要排多高（设计像素）：全是招募卡的页有「婉拒」键（add_recruit_decline）；路线卡选中后写结局名，按最多的那张留
const UNDER_GAP := 8.0   # 「婉拒」键离卡片
const UNDER_KEY := 34.0   # 这时「婉拒」键的高（原 38）
func _under_h() -> float:
	if g.choice_kind == "cross":
		var rows := 0
		for o in g.choices:
			rows = maxi(rows, _known_ends(o).size())
		return NodeCardsUI.NAME_LH_LOW * rows
	if g.choice_kind == "level" and g.choices.all(func(o): return o.get("kind", "") == "recruit"):
		return UNDER_GAP + UNDER_KEY
	return 0.0


## 这张路线卡能写出来的结局（只写已达成过的）
func _known_ends(o: Dictionary) -> Array:
	return (o.get("node", {}).get("ends", []) as Array).filter(func(e): return Cfg.endings_cleared.has(e))


func _fit_row(n: int) -> void:
	card_w = CARD_W
	row_sep = ROW_SEP
	row_k = 1.0
	if n <= 0:
		return
	var ins: Array = Cfg.safe_insets()
	var avail: float = (g.panel.size.x - float(ins[0]) - float(ins[2]) - 2.0 * ROW_MARGIN) / card_scale()
	var gaps := float(n - 1)
	if gaps > 0.0:
		row_sep = clampf((avail - n * CARD_W) / gaps, ROW_SEP_MIN, ROW_SEP)
	card_w = floorf(clampf((avail - gaps * row_sep) / n, CARD_W_MIN, CARD_W))
	row_k = minf(1.0, avail / (n * card_w + gaps * row_sep))


func cards_top() -> float:
	var L: Dictionary = lay()
	if L.phone and g.panel != null:
		# 标题块 + 缩小后的卡片整体上下居中，卡片顶边不早于原来的 80
		var block: float = HEADER_H + (row_h if row_h > 0.0 else card_h()) * CARD_SCALE_PHONE * row_k
		return maxf(CARDS_TOP_PHONE, round((g.panel.size.y - block) / 2.0) + HEADER_H)
	return page_y + page_k * float(L.cards_top) + (_sub_up(g.panel.size, panel_sub_text) if L.touch and g.panel != null else 0.0)


func card_h() -> float:
	return minf(CARD_H, g.panel.size.y - CARDS_TOP_PHONE - 12.0) if lay().touch else CARD_H


func _init(game: Game) -> void:
	g = game
	motion = CardMotion.new(game)


## 卡片是否"被选中"：用手柄 / 方向键时看焦点，否则看鼠标悬停
func card_hot(card: Button, i: int) -> bool:
	if Pad.using or g.kb_nav:
		return i == g.nav_sel
	return card.is_hovered()


static func confirm_on() -> bool:
	return Bal.v("ui/pick_confirm", 1.0) > 0.0


## 卡片画成「选中」的强高亮：开了确定步骤时只看 sel_i（悬停只给细边，card_hover_only），关了照旧看悬停 / 焦点
func card_on(card: Button, i: int) -> bool:
	return i == sel_i if confirm_on() else card_hot(card, i)


## 只是鼠标悬停 / 键盘焦点、还没选中：画一道细青边提示「可以点」
func card_hover_only(card: Button, i: int) -> bool:
	return confirm_on() and i != sel_i and card_hot(card, i)


## 换一批选项（弹出面板 / 商人开张、刷新）：清掉选中，重新开始 CONFIRM_LOCK 计时
func sel_reset(lock := true) -> void:
	sel_i = -1
	if lock:
		sel_t0 = UM.now()
		_tap_until = -10.0


func _sel_ready() -> bool:
	return UM.now() - sel_t0 >= CONFIRM_LOCK


## 点一下就生效时的防误触（12-28 用户「点击两次才确认…第一下没有任何反馈」）：面板弹出 CONFIRM_LOCK 秒内的点击不算；
## 打架时连点攻击撞上弹出的，每多点一下再往后锁 TAP_GAP 秒，最多锁到弹出后 TAP_MAX 秒——停手再点就是真的要选
const TAP_GAP := 0.28
const TAP_MAX := 1.1
var _tap_until := -10.0

func _tap_ok() -> bool:
	var now: float = UM.now()
	if now >= maxf(sel_t0 + CONFIRM_LOCK, _tap_until):
		return true
	_tap_until = minf(now + TAP_GAP, sel_t0 + TAP_MAX)
	return false


func _sel_count() -> int:
	return g.shop_items.size() if g.state == Game.S.SHOP else g.choices.size()


func _commit(i: int) -> void:
	if g.state == Game.S.SHOP:
		g.shop_sys.buy(i)
	else:
		g.progression.pick(i)


func _sel_redraw() -> void:
	for box in [g.panel_box, g.panel_col]:
		for c in box.get_children():
			if c is Control:
				(c as Control).queue_redraw()
	if decline_btn != null and decline_btn.visible:
		decline_btn.queue_redraw()
	g.panel_fg.queue_redraw()


## 只选中第 i 项（不生效）：点卡 / 数字键 / 方向键
func select(i: int) -> void:
	if i < 0 or i >= _sel_count():
		return
	g.nav_sel = i
	if i != sel_i:
		sel_i = i
		Sfx.play("ui_move", -4.0)
	_sel_redraw()


## 点卡 / 数字键：没开确定步骤就直接生效；已选中同一项（且过了弹出锁）= 确定；否则只选中
func choose(i: int) -> void:
	if i < 0 or i >= _sel_count():
		return
	if not confirm_on():
		if _tap_ok():
			_commit(i)
		else:
			g.nav_sel = i   # 还锁着：只把高亮移过去
			_sel_redraw()
		return
	if i == sel_i and _sel_ready():
		_commit(i)
		return
	select(i)


## 确认键（Enter / 手柄 Ⓐ）/「确定」：有选中的就生效（过了弹出锁）；还没选中就先选中当前焦点
func confirm_key() -> void:
	var n := _sel_count()
	if n <= 0:
		return
	if not confirm_on():
		if _tap_ok():
			_commit(clampi(g.nav_sel, 0, n - 1))
		return
	if sel_i < 0 or sel_i >= n:
		select(clampi(g.nav_sel, 0, n - 1))
		return
	if _sel_ready():
		_commit(sel_i)


## 面板底部的按钮（商店：刷新 / 离开）：A 风格暗底细边；可带线性图标、源石锭价格、备注、按键牌。鼠标与触屏都能点
func button(text: String, r: Rect2, cb: Callable, enabled: bool, icon := "", note := "", price := -1, key := "") -> void:
	var b := Button.new()
	b.set_meta("shopbtn", true)
	# 触屏：控件上下各扩 20、左右各扩 6 当点击区（40 高 → 80），图形仍画在原来的 r 里
	var pad := Vector2(6, 20) if Pad.touch_ui() else Vector2.ZERO
	b.position = r.position - pad
	b.size = r.size + pad * 2.0
	b.focus_mode = Control.FOCUS_NONE
	b.disabled = not enabled
	var empty := StyleBoxEmpty.new()
	for st in ["normal", "hover", "pressed", "disabled", "focus"]:
		b.add_theme_stylebox_override(st, empty)
	b.draw.connect(func():
		nudge_draw(b)
		var hov: bool = b.is_hovered() and enabled
		var br := Rect2(pad, r.size)
		var fg: Color = UI.TEXT if enabled else UI.SUB
		b.draw_rect(br, Color(0.03, 0.035, 0.045, 0.97 if _on_console(g.panel.size, b.position.y + b.size.y) else 0.82))   # 压在指挥台上时垫实，血量不从键里透出来
		b.draw_rect(br, Color(1, 1, 1, 0.6 if hov else (0.3 if enabled else 0.12)), false, 1.0)
		if hov:
			b.draw_rect(br.grow(2.0), Color(UI.CYAN.r, UI.CYAN.g, UI.CYAN.b, 0.35), false, 1.0)
		var x := pad.x + 16.0
		if icon != "":
			UI.icon(b, icon, Vector2(x + 9, b.size.y / 2.0), 18.0, fg)
			x += 26.0
		var two := false   # 外文：备注另起一行，第一行跟着往上让
		if note != "" and Loc.on():
			var x1: float = x + UI.tw(g.font, text, 14) + 10.0 + (22.0 + UI.cwidth(g.font, str(price), 18) + 8.0 if price >= 0 else 0.0)
			two = x1 + UI.tw(g.font, note, 11) > br.end.x - 6.0
		if two:
			b.draw_set_transform(Vector2(0, -7.0))
		if Loc.on():   # 外文：字和价格一起收进键里（docs/276 §16.7）
			var xr: float = b.size.x - UI.cwidth(g.font, key, 11) - 36.0 if key != "" and not Pad.touch_ui() else br.end.x - 8.0
			x += UI.text_w(b, g.font, Vector2(x, b.size.y / 2.0 + 5), text, 14, fg, xr - x - (32.0 + UI.cwidth(g.font, str(price), 18) if price >= 0 else 0.0), HORIZONTAL_ALIGNMENT_LEFT) + 10.0
		else:
			UI.text(b, g.font, Vector2(x, b.size.y / 2.0 + 5), text, 14, fg)
			x += g.font.get_string_size(UI.Loc.s(text), HORIZONTAL_ALIGNMENT_LEFT, -1, UI.fs(14)).x + 10.0   # 按译文量宽（11-17 体检：英文「Refresh Stock」压在价格图标上）
		if price >= 0:
			b.draw_texture_rect(g.tex.ingot, Rect2(Vector2(x, b.size.y / 2.0 - 7), Vector2(18, 14)), false, Color(1, 1, 1, 1.0 if enabled else 0.5))
			UI.ctext(b, g.font, Vector2(x + 22, b.size.y / 2.0 + 7), str(price), 18, fg)
			x += 22.0 + UI.cwidth(g.font, str(price), 18) + 8.0
		if two:
			b.draw_set_transform(Vector2.ZERO)
		if note != "" and Loc.on():   # 外文：右边放不下就写在下面一行（docs/276 §16.7）
			if not two:
				UI.text(b, g.font, Vector2(x, b.size.y / 2.0 + 5), note, 11, UI.SUB)
			else:
				UI.text_w(b, g.font, Vector2(pad.x + 16.0 + (26.0 if icon != "" else 0.0), b.size.y / 2.0 + 15.0), note, 11, UI.SUB, br.end.x - pad.x - (48.0 if icon != "" else 22.0), HORIZONTAL_ALIGNMENT_LEFT)
		elif note != "" and br.end.x - x > 24.0:
			UI.text(b, g.font, Vector2(x, b.size.y / 2.0 + 5), note, 11, UI.SUB, HORIZONTAL_ALIGNMENT_LEFT, br.end.x - x - 6.0)
		if key != "" and not Pad.touch_ui():
			UI.keycap(b, g.font, Vector2(b.size.x - UI.cwidth(g.font, key, 11) - 28, b.size.y / 2.0 - 9), key, fg, 11))
	b.mouse_entered.connect(b.queue_redraw)
	b.mouse_exited.connect(b.queue_redraw)
	b.pressed.connect(func():
		if not detail_close():
			cb.call())
	g.panel.add_child(b)


func build(parent: Node) -> void:
	var theme := Theme.new()
	theme.default_font = g.font
	theme.default_font_size = 18
	g.panel = Control.new()
	g.panel.theme = theme
	g.panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	g.panel.visible = false
	parent.add_child(g.panel)
	# 灰阶压暗带（方案 A，仿原作局内弹窗）：读屏幕纹理，把背后的战场变灰变暗；位置按界面类型在 _layout_panel 里设
	panel_band = ColorRect.new()
	var sm := ShaderMaterial.new()
	sm.shader = load("res://shaders/ui_band.gdshader")
	panel_band.material = sm
	panel_band.mouse_filter = Control.MOUSE_FILTER_IGNORE
	g.panel.add_child(panel_band)
	_warm_band(parent, sm.shader)
	# 标题 / 商人立绘 / 事件插画画在这一层：在压暗带之上、卡片之下
	g.panel_fg = Control.new()
	g.panel_fg.set_anchors_preset(Control.PRESET_FULL_RECT)
	g.panel_fg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	g.panel_fg.draw.connect(draw_bg)
	g.panel.add_child(g.panel_fg)
	# 强制招募画面的「婉拒」（add_recruit_decline）：招募卡下方居中、次一级的小按钮
	decline_btn = Button.new()
	decline_btn.anchor_left = 0.5
	decline_btn.anchor_right = 0.5
	decline_btn.anchor_top = 1.0
	decline_btn.anchor_bottom = 1.0
	decline_btn.offset_left = -170.0
	decline_btn.offset_right = 170.0
	decline_btn.offset_top = -86.0
	decline_btn.offset_bottom = -48.0
	decline_btn.focus_mode = Control.FOCUS_NONE
	for st in ["normal", "hover", "pressed", "disabled", "focus"]:
		decline_btn.add_theme_stylebox_override(st, StyleBoxEmpty.new())
	decline_btn.draw.connect(_draw_decline)
	decline_btn.mouse_entered.connect(decline_btn.queue_redraw)
	decline_btn.mouse_exited.connect(decline_btn.queue_redraw)
	decline_btn.pressed.connect(func():
		if not detail_close():
			choose(int(decline_btn.get_meta("i", -1))))
	decline_btn.visible = false
	g.panel_box = HBoxContainer.new()
	g.panel_box.add_theme_constant_override("separation", 36)
	g.panel_box.alignment = BoxContainer.ALIGNMENT_CENTER
	g.panel_box.set_anchors_preset(Control.PRESET_FULL_RECT)
	g.panel_box.offset_top = 184
	g.panel_box.offset_bottom = -100
	g.panel.add_child(g.panel_box)
	# 事件选项（C 版式）：右半屏竖排的选项条。外面套一层竖向滚动（11-05 用户「把事件的做成那种可以滚动的」：深蓝之心 7 个选项放不下，
	# 「离开」在屏幕外点不到）——卡高不变；滚轮 / 触屏拖动 / 上下键都能滚，焦点移到屏外的卡时自动滚过去，能滚时上下边缘渐隐 + 小箭头
	g.panel_scroll = ScrollContainer.new()
	g.panel_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	g.panel_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER   # 不画滚动条，用边缘渐隐 + 箭头提示
	_ev_dock()
	g.panel_col = VBoxContainer.new()
	g.panel_col.add_theme_constant_override("separation", 14)
	g.panel_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	g.panel_col.visible = false
	g.panel_scroll.visible = false
	g.panel_scroll.add_child(g.panel_col)
	g.panel.add_child(g.panel_scroll)
	# 最上层：说明被截断（排不下末行带「…」）的卡片，悬停 / 焦点时在这里画完整说明
	g.panel_tip = Control.new()
	g.panel_tip.set_anchors_preset(Control.PRESET_FULL_RECT)
	g.panel_tip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	g.panel_tip.z_index = 10
	g.panel_tip.draw.connect(draw_panel_tip)
	g.panel.add_child(g.panel_tip)
	g.panel.gui_input.connect(func(e: InputEvent):   # 点在说明框里、两张卡中间的空处：也收起（卡和按钮自己会问 detail_close）
		if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT and not e.pressed:
			detail_close())
	# 事件标题的衬线字；没导入（别的工作区的 .godot 缓存里还没有）就用 UI 字体
	var sf: Font = load("res://fonts/serif.ttf") if ResourceLoader.exists("res://fonts/serif.ttf") else null
	if sf != null:
		sf.fallbacks = [g.font]
		serif = sf
	else:
		serif = g.font


## 压暗带着色器预热（10-22 网页开局掉帧：第一次升级弹出选卡时当帧编译这支读屏着色器 + 拷屏，网页上卡约 200 ms）：
## 进局后在界面层左上角放一个 1×1 的同款材质，参数设成原样输出（不去色、不压暗、无渐隐），渲染约 0.2 秒后删掉——
## 着色器在进局时就编译好，那个像素输出的就是它底下原来的颜色，画面不变。不能中途读屏的设备（Cfg.screen_copy_ok）不做
func _warm_band(parent: Node, shader: Shader) -> void:
	if g.demo_op != "" or not Cfg.screen_copy_ok() or DisplayServer.get_name() == "headless":
		return
	var w := ColorRect.new()
	var wm := ShaderMaterial.new()
	wm.shader = shader
	wm.set_shader_parameter("desat", 0.0)
	wm.set_shader_parameter("dim", 1.0)
	wm.set_shader_parameter("fade_px", 0.0)
	wm.set_shader_parameter("rect_size", Vector2.ONE)
	w.material = wm
	w.mouse_filter = Control.MOUSE_FILTER_IGNORE
	w.position = Vector2.ZERO
	w.size = Vector2.ONE
	parent.add_child(w)
	g.get_tree().create_timer(0.2, true, false, true).timeout.connect(w.queue_free)


## 亮地面的主题（map json 的 panel_dim，萨米雪原）：面板开着时世界亮度乘这个系数，0.15 秒过去；没写的主题恒为 1。后期层每帧读（post_fx / optical）
var _wdim := 1.0
var _wdim_f := -1
func world_dim() -> float:
	var f: int = Engine.get_process_frames()
	if f == _wdim_f:
		return _wdim
	_wdim_f = f
	var to: float = 1.0
	if g.map != null and g.panel != null and g.panel.visible:
		to = float(g.map.theme.get("panel_dim", 1.0))
	_wdim = move_toward(_wdim, to, g.get_process_delta_time() / 0.15 * 0.6)
	return _wdim


## 压暗带与卡片容器的布局：选卡在顶栏与底栏之间；商人压暗到底部；事件整屏灰阶（C 版式）
func layout(kind: String) -> void:
	var vs: Vector2 = g.panel.size   # 触屏界面层放大后 = UI 逻辑尺寸（桌面就是视口尺寸）
	var sm: ShaderMaterial = panel_band.material
	var top := 64.0
	var bot := vs.y - 108.0
	var fade := 34.0
	var desat := 0.85
	var dim := 0.5
	if kind == "shop":
		bot = vs.y - 56.0
	elif kind == "cross":
		desat = 0.6   # 翻节点卡（docs/154）：压暗但保留战场氛围
		dim = 0.42
	elif kind == "event":
		top = 0.0
		bot = vs.y
		fade = 0.0
		desat = 1.0
		dim = 0.46
	if g.map != null and float(g.map.theme.get("panel_dim", 1.0)) < 1.0:   # 世界已经整体压暗：这里少去色、少压，留住夜雪的蓝
		desat = minf(desat, 0.35)
		dim = 0.66
	if lay().touch:
		# 手机：面板标题压在顶栏上（逻辑高只有约 481），压暗带从顶到底，顶栏一起变灰变暗
		top = 0.0
		bot = vs.y
		fade = 0.0
	panel_band.position = Vector2(0, top)
	panel_band.size = Vector2(vs.x, bot - top)
	sm.set_shader_parameter("rect_size", panel_band.size)
	sm.set_shader_parameter("fade_px", fade)
	sm.set_shader_parameter("desat", desat)
	sm.set_shader_parameter("dim", dim)
	if kind == "shop":
		g.panel_box.anchor_left = 0.5
		g.panel_box.anchor_right = 0.5
		g.panel_box.offset_left = -280.0
		g.panel_box.offset_right = 588.0
		g.panel_box.offset_top = 222.0
	else:
		g.panel_box.anchor_left = 0.0
		g.panel_box.anchor_right = 1.0
		g.panel_box.offset_left = 0.0
		g.panel_box.offset_right = 0.0
		g.panel_box.offset_top = cards_top()
	# 手机横屏三选一：整排卡片以顶边中点为轴等比缩小（商店 / 事件不缩）
	var sc: float = card_scale() * row_k if kind != "shop" and kind != "event" else 1.0
	g.panel_box.scale = Vector2(sc, sc)
	g.panel_box.pivot_offset = Vector2(vs.x / 2.0, 0.0)
	if kind != "shop" and kind != "event":
		# 缩放前整排比面板宽（手机 5 张：设计宽 1224 > 界面宽 1044）时，HBox 会从左锚点往右撑开、缩放轴心就偏了：
		# 按整排实际宽度左右对称撑开，轴心放在整排中点
		var n: int = g.choices.size()
		var bw: float = maxf(vs.x, n * card_w + maxf(0.0, n - 1.0) * row_sep)
		g.panel_box.offset_left = (vs.x - bw) / 2.0
		g.panel_box.offset_right = (bw - vs.x) / 2.0
		g.panel_box.pivot_offset = Vector2(bw / 2.0, 0.0)
	g.panel_box.visible = kind != "event"
	g.panel_col.visible = kind == "event"
	g.panel_scroll.visible = kind == "event"
	g.panel_scroll.scroll_vertical = 0   # 每次打开从顶上开始
	_ev_nav_seen = -1
	if kind == "event":
		ev_place()


## 选项滚动区的桌面位置：中线右侧 12 起、宽 596，顶边到选项列顶边，底下留一行给「点击选项…」提示；触屏和 squeezed 在 ev_place 里按 ev_frame 摆
func _ev_dock() -> void:
	var s: ScrollContainer = g.panel_scroll
	s.scale = Vector2.ONE
	s.anchor_left = 0.5
	s.anchor_right = 0.5
	s.anchor_top = 0.0
	s.anchor_bottom = 1.0
	s.offset_left = 12
	s.offset_right = 608
	s.offset_top = float(lay().ev_col_top)
	s.offset_bottom = -EV_HINT_ROOM


## 事件页要不要缩（squeezed）。换了事件外观的主题（ev_skin，萨米，还没开放）照旧
func ev_squeezed() -> bool:
	return squeezed() and ev_skin() == null


## 事件设计框在面板里的位置：{k, o, cx}——设计坐标 d（桌面坐标，中线 cx）画到面板上是 o + k * d。
## 桌面原样（k = 1、o = 0、cx = 视口中线），中文界面放大时缩进顶栏和指挥台之间（EV_STAGE）；触屏按安全区（灵动岛 / B站胶囊 / 底部横条）等比缩放后居中，k ≤ 1
func ev_frame() -> Dictionary:
	var vs: Vector2 = g.panel.size
	if ev_squeezed():
		var S := stage_fit(EV_STAGE, EV_CX)
		S["cx"] = EV_CX
		return S
	if not lay().touch:
		return {"k": 1.0, "o": Vector2.ZERO, "cx": vs.x / 2.0}
	var ins: Array = Cfg.safe_insets()
	var top: float = maxf(float(ins[1]), EV_HUD_TOP)   # 顶栏（源石锭 / 藏品 / 暂停）不压标题
	var sr := Rect2(float(ins[0]), top, vs.x - float(ins[0]) - float(ins[2]), vs.y - top - float(ins[3]))
	var k: float = minf(1.0, minf(sr.size.x / EV_DW, sr.size.y / EV_DH))
	var o: Vector2 = (sr.get_center() - k * Vector2(EV_DW / 2.0, EV_DY0 + EV_DH / 2.0)).round()   # 设计框 x 0..EV_DW（中线 EV_CX 偏左 12：右侧选项列宽 596 + 12）
	return {"k": k, "o": o, "cx": EV_CX}


## 触屏：选项滚动区按设计框摆（设计尺寸 596 × 到框底留一行提示，整块 scale = k）；桌面用建面板时的锚点不动。
## squeezed：同样整块缩，底边到指挥台上面（提示写在「选择一项」右边，不用留行）
var _ev_moved := false
func ev_place() -> void:
	if g.panel_scroll == null:
		return
	var sq := ev_squeezed()
	if not lay().touch and not sq:
		if _ev_moved:   # 上一次开事件页时挪过，后来界面大小或语言改了：放回原位
			_ev_moved = false
			_ev_dock()
		return
	_ev_moved = true
	var F := ev_frame()
	var k: float = F.k
	var pos: Vector2 = F.o + k * Vector2(F.cx + 12.0, EV_STAGE_COL if sq else EV_COL_TOP)
	var sz := Vector2(596.0, (g.panel.size.y - STAGE_BOT - pos.y) / k if sq else EV_DY0 + EV_DH - EV_HINT_ROOM - EV_COL_TOP)
	if g.panel_scroll.anchor_left != 0.0 or g.panel_scroll.anchor_bottom != 0.0:
		g.panel_scroll.set_anchors_preset(Control.PRESET_TOP_LEFT)
	if g.panel_scroll.position != pos or g.panel_scroll.size != sz or g.panel_scroll.scale.x != k:
		g.panel_scroll.position = pos
		g.panel_scroll.size = sz
		g.panel_scroll.scale = Vector2(k, k)


func draw_bg() -> void:
	var vs := g.panel_fg.size
	match g.choice_kind:
		"shop":
			g.shop_ui.draw_bg(vs)
		"event":
			draw_event_bg(vs)
		_:
			var en_label := "RELIC" if g.choice_kind == "relic" else ("NODE" if g.choice_kind == "cross" else ("SQUAD SWAP" if g.choice_kind == "swap" else ("GROWTH PATH" if g.choice_kind == "branch" else ("TOTEM" if g.choice_kind == "mech" else "LEVEL UP"))))
			if g.choice_kind == "offer" or (g.choices.size() > 0 and g.choices.all(func(o): return o.get("kind", "") == "recruit")):
				en_label = "RECRUIT"   # 入队邀请二选一（docs/252）同招募
			var L: Dictionary = lay()
			var ph: bool = L.touch
			# 手机：标题整体下移 4（英文小标原来基线 12，顶边贴着画面上沿被切掉一截）；顶栏中央的计时器在选卡时不画（hud.panel_over_top）
			var sub_s: String = panel_sub_text
			if Loc.on() and g.choice_kind == "cross" and g.endg.flipped >= 0:   # 外文那句比翻开的卡宽，只剩两头露在外面：翻开后不画（docs/276 §16.7）
				sub_s = ""
			var sq: bool = squeezed()
			var ko := Vector2(vs.x / 2.0 * (1.0 - page_k) + nudge().x, page_y)   # squeezed：设计坐标 d 画到 ko + page_k * d
			if sq:
				g.panel_fg.draw_set_transform(ko, 0.0, Vector2(page_k, page_k))
				header(vs, en_label + "  ·  CHOOSE ONE", g.panel_title_text, sub_s, CARDS_TOP - HEAD_STAGE)
				g.panel_fg.draw_set_transform_matrix(Transform2D.IDENTITY)
			else:
				header(vs, en_label + "  ·  CHOOSE ONE", g.panel_title_text, sub_s, cards_top() - float(L.title_up) - (_sub_up(vs, panel_sub_text) if sub_s == "" else 0.0))
			if not ph:   # 手机：卡片顶到底，没有提示行的位置（点卡片本身就是操作）
				var hint := "←→ 选择 · Ⓐ 确认" if Pad.using else ("点击卡片选择" if Pad.touch else "点击卡片，或按 1–%d 选择" % g.choices.size())
				if g.choice_kind == "cross":
					hint = "←→ 选择 · Ⓐ 翻开" if Pad.using else ("点击卡片翻开" if Pad.touch else "点击卡片翻开，或按 1–%d" % g.choices.size())
				if confirm_on():   # 选中再确定（choose）
					if g.choice_kind == "cross":
						hint = "←→ 选中 · Ⓐ 翻开" if Pad.using else ("点击卡片选中，再点一次翻开" if Pad.touch else "点击或按 1–%d 选中，再点一次或按 Enter 翻开" % g.choices.size())
					else:
						hint = "←→ 选中 · Ⓐ 确定" if Pad.using else ("点击卡片选中，再点一次确定" if Pad.touch else "点击或按 1–%d 选中，再点一次或按 Enter 确定" % g.choices.size())
				var hint_y: float = CARDS_TOP + CARD_H * row_k + 26
				if sq:   # 排在「婉拒」键 / 结局名下面
					hint_y = page_y + page_k * (hint_y + page_under)
				if not _hint_aside(vs, [hint], hint_y):
					UI.text(g.panel_fg, g.font, Vector2(0, hint_y), hint, 12, UI.SUB, HORIZONTAL_ALIGNMENT_CENTER, vs.x)
			motion.draw_under(g.panel_fg)   # 藏品光柱（压暗带之上、卡片之下）
			if g.choice_kind == "cross":
				var inv: Transform2D = g.panel_fg.get_global_transform().affine_inverse()
				var rects: Array = []
				for cd in g.panel_box.get_children():
					if cd is Button:
						rects.append(inv * (cd as Control).get_global_rect())
				NodeCardsUI.draw_bg(g.panel_fg, vs, rects, g.endg.flipped, UM.now(), cards_top())
				# 卡外结局名：只给悬停 / 选中且真带路线的那张；切卡淡入淡出；翻开后消失。电脑压在操作说明下面，手机贴卡底、不出画面
				var bi := 0
				for cd in g.panel_box.get_children():
					if not (cd is Button) or bi >= rects.size() or bi >= g.choices.size():
						continue
					var ne: Array = _known_ends(g.choices[bi])
					var on: bool = g.endg.flipped < 0 and not ne.is_empty() and (card_hot(cd as Button, bi) or card_on(cd as Button, bi))
					var al: float = _ease_meta(cd, "names_a", 1.0 if on else 0.0, 0.16)
					if sq:   # 紧贴卡底写，和卡片一起缩（_under_h 留了行）
						g.panel_fg.draw_set_transform(ko, 0.0, Vector2(page_k, page_k))
						NodeCardsUI.draw_route_names(g.panel_fg, Rect2((rects[bi].position - ko) / page_k, rects[bi].size / page_k), ne, al, g.font, 0.0, INF, 14, false, INF, true)
						g.panel_fg.draw_set_transform_matrix(Transform2D.IDENTITY)
						bi += 1
						continue
					var y_min: float = (CARDS_TOP + CARD_H * row_k + 34.0) if not lay().touch else 0.0
					NodeCardsUI.draw_route_names(g.panel_fg, rects[bi], ne, al, g.font, y_min, vs.y - 6.0, 16 if lay().touch else 14, _on_console(vs, vs.y - 10.0, true) if lay().touch else _on_console(vs, y_min + 22.0 * ne.size()), g.hud_view.v3.rect(vs).end.x + 14.0 if Loc.on() and not lay().touch else INF)
					bi += 1


## 外文的副标题：让开两边的顶栏读数，折两行（docs/276 §16.7）
func _sub_rows(vs: Vector2, sub: String) -> Dictionary:
	var sw: float = vs.x - 2.0 * (190.0 if lay().touch else 180.0)
	var sf := UI.fit_rows(g.font, sub, 13, sw, 2)
	if sf.lines.size() > 1:
		sf = UI.rows_px(g.font, sub, mini(int(sf.size), 14), sw, 2, 14, true)
		for rows in [2, 3]:   # 界面大小 110% 时手机更窄，换人页那句两行写不完：换窄体，再不行三行
			if not sf.fit:
				sf = UI.rows_px(g.font, sub, 14, sw, rows, 14, true, true)
	return sf


## 副标题比一行多占的高。末行留在原来的位置，小签和标题往上让这么多；平板上标题离顶边只有 4，改成卡片往下让（cards_top；docs/276 §16.7）
func _sub_up(vs: Vector2, sub: String) -> float:
	if sub == "" or not Loc.on():
		return 0.0
	var sf := _sub_rows(vs, sub)
	return (sf.lines.size() - 1) * float(sf.lh)


## 面板标题（原作「选择支援」）：英文小标签 + 大标题（两侧渐隐细线 + 靠近文字的短粗线）+ 一行说明
func header(vs: Vector2, micro: String, title: String, sub: String, y0 := 104.0) -> void:
	var c := vs.x / 2.0
	var sf := {}
	if sub != "" and Loc.on():
		sf = _sub_rows(vs, sub)
		y0 -= _sub_up(vs, sub)
	var mw := UI.en_width(g.font, micro, 12, 4.0)
	UI.en(g.panel_fg, g.font, Vector2(c - mw / 2.0, y0 + 12), micro, 12, UI.SUB, 4.0)
	var sq := squeezed()   # 界面放大时整页要缩：标题块收紧一点，省出来的给卡片（HEAD_STAGE）
	UI.heading(g.panel_fg, g.font, Vector2(c, y0 + (32.0 if sq else (33.0 if Loc.on() and lay().touch else 36.0))), title, 30, UI.TEXT, 290.0)
	if not sf.is_empty():   # 往标题靠一点：选中的卡抬起来时不盖住这一行（中文会盖住一截，见 docs/276 §16.7）
		UI.draw_rows(g.panel_fg, sf.get("font", g.font), Vector2(0, y0 + 65.0), sf, Color(0.67, 0.7, 0.74), HORIZONTAL_ALIGNMENT_CENTER, vs.x)
	elif sub != "":
		UI.text(g.panel_fg, g.font, Vector2(0, y0 + (61.0 if sq else 70.0)), sub, 13, Color(0.67, 0.7, 0.74), HORIZONTAL_ALIGNMENT_CENTER, vs.x)


func event_art(key: String) -> Dictionary:
	if ev_art.get("key", "") == key:
		return ev_art
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(key)
	var a := {"key": key, "blobs": [], "streaks": [], "dots": [], "bars": [], "ensos": []}
	a.panel = UI.jag_rect(Rect2(0, 0, 560, 500), 8.0, 12.0, rng)
	for k in 9:
		var y: float = rng.randf_range(-30.0, 60.0) if rng.randf() < 0.5 else rng.randf_range(430.0, 530.0)
		a.blobs.append(UI.blob(Vector2(rng.randf_range(-20.0, 580.0), y), rng.randf_range(40.0, 110.0), rng))
	for k in 5:
		var bp := UI.brush_poly(Vector2(rng.randf_range(-80.0, 200.0), rng.randf_range(60.0, 380.0)), rng.randf_range(260.0, 460.0), rng.randf_range(6.0, 16.0), rng)
		var rot := Transform2D(deg_to_rad(rng.randf_range(-30.0, -18.0)), Vector2.ZERO)
		var out := PackedVector2Array()
		for q in bp:
			out.append(Vector2(280, 250) + rot * (q - Vector2(280, 250)))
		a.streaks.append(out)
	for k in 18:
		a.dots.append([Vector2(rng.randf_range(20.0, 540.0), rng.randf_range(20.0, 480.0)), rng.randf_range(0.8, 3.2)])
	for k in 4:
		var bar := UI.jag_rect(Rect2(0, 0, 596, 100), 1.5, 9.0, rng, "tbl")
		for j in bar.size():
			if bar[j].x < 20.0:
				bar[j].x += rng.randf_range(-4.0, 10.0)
		a.bars.append(bar)
		a.ensos.append(UI.enso(Vector2(56, 50), 36.0, 3.0, rng))
	a.emblem = UI.curly_lines(Vector2.ZERO, 24.0 * 0.38, 24.0, 16, 24.0 * 0.14, rng)
	a.emblem_small = UI.curly_lines(Vector2.ZERO, 9.0 * 0.38, 9.0, 12, 9.0 * 0.16, rng)
	ev_art = a
	return a


func ink_grad() -> GradientTexture2D:
	if ink_tex == null:
		var gr := Gradient.new()
		gr.offsets = PackedFloat32Array([0.0, 0.3, 0.6, 0.88, 1.0])
		gr.colors = PackedColorArray([Color("dcd7ce"), Color("aca79e"), Color("5f5c57"), Color("1c1c1d"), Color("1c1c1d")])
		ink_tex = GradientTexture2D.new()
		ink_tex.gradient = gr
		ink_tex.fill = GradientTexture2D.FILL_RADIAL
		ink_tex.fill_from = Vector2(0.5, 0.42)
		ink_tex.fill_to = Vector2(1.08, 0.42)
		ink_tex.width = 256
		ink_tex.height = 256
	return ink_tex


var ev_shown_t := 0.0   # 事件面板这一屏弹出的界面时刻（check_event_panel 防抖）


## 事件面板兜底（10-29 用户卡死：标题和叙述在、选项一条都没有）：弹出 0.6 秒后选项列不可见或没有可见的选项条，
## 交给 endings.recover_panel 重建成「离开」一屏。每帧画事件底时查（draw_event_bg）；now = true 时立即查（测试用）
func check_event_panel(now := false) -> bool:
	if g.state != Game.S.CHOICE or g.choice_kind != "event" or not g.panel.visible:
		return true
	var ok: bool = g.panel_col.visible and g.panel_col.get_children().any(func(c): return c is Control and c.visible and not c.is_queued_for_deletion())
	if ok or (not now and UM.now() - ev_shown_t < 0.6):
		return ok
	ev_shown_t = UM.now()
	if now:
		g.endg.recover_panel()
	else:
		g.endg.recover_panel.call_deferred()
	return false


## 主题的事件面板外观（清单 ui.event_skin，萨米 docs/397 §9）：有就整块交给它画，没有（水月）= 下面原来的画法
var _ev_skin = null
var _ev_skin_done := false

func ev_skin():
	if not _ev_skin_done:
		_ev_skin_done = true
		var sp := str((ThemePack.manifest().get("ui", {}) as Dictionary).get("event_skin", ""))
		if sp != "" and ResourceLoader.exists(sp):
			_ev_skin = load(sp).new()
	return _ev_skin


func draw_event_bg(vs: Vector2) -> void:
	var sk = ev_skin()
	if sk != null:
		sk.draw_bg(self, vs)
		return
	check_event_panel()
	var F := ev_frame()
	var sq := ev_squeezed()
	if lay().touch or sq:
		ev_place()   # 转屏 / 安全区变了跟着摆
		g.panel_fg.draw_set_transform(F.o, 0.0, Vector2(F.k, F.k))
	var art := event_art(g.panel_title_text)
	var cx: float = F.cx
	var p0 := Vector2(cx - 576.0, 120.0)
	var pts: PackedVector2Array = art.panel
	var tp := PackedVector2Array()
	var uv := PackedVector2Array()
	for q in pts:
		if sq:   # 撕纸边上下各探出 8：收进 EV_STAGE；图不缩，上下各少露一点
			q.y = remap(q.y, -8.0, 508.0, 0.0, EV_STAGE.size.y)
		tp.append(p0 + q)
		uv.append(Vector2(clampf(q.x / 560.0, 0.0, 1.0), clampf(q.y / 500.0, 0.0, 1.0)))
	var cg := event_cg()
	if cg != null:
		UI.fill_poly(g.panel_fg, tp, Color.WHITE, uv, cg)
	else:
		_draw_ink_art(art, p0, tp)
	# 底部压暗，放事件名与剧情
	_event_caption(art, p0, cx)
	g.panel_fg.draw_set_transform_matrix(Transform2D.IDENTITY)


## 没有插画时的墨色底：灰阶渐变 + 墨点笔触 + 彩色节点图标（C 版式）
func _draw_ink_art(art: Dictionary, p0: Vector2, tp: PackedVector2Array) -> void:
	var uv := PackedVector2Array()
	for q in art.panel:
		uv.append(Vector2(clampf(q.x / 560.0, 0.0, 1.0), clampf(q.y / 500.0, 0.0, 1.0)))
	UI.fill_poly(g.panel_fg, tp, Color.WHITE, uv, ink_grad())
	for b in art.blobs:
		UI.fill_poly(g.panel_fg, offset_poly(b, p0, tp), Color(0.047, 0.047, 0.05, 0.5))
	for s in art.streaks:
		UI.fill_poly(g.panel_fg, offset_poly(s, p0, tp), Color(0.08, 0.08, 0.085, 0.35))
	for d in art.dots:
		g.panel_fg.draw_circle(p0 + d[0], d[1], Color(0.047, 0.047, 0.05, 0.55))
	# 蓝色微光 + 节点图标（彩色；安全屋用休整图标，其余是「不期而遇」）
	var ac := p0 + Vector2(280, 158)
	for k in 5:
		g.panel_fg.draw_circle(ac, 120.0 - k * 20.0, Color(0.18, 0.72, 1.0, 0.05))
	var nk := event_node_kind()
	NodeIcons.draw(g.panel_fg, nk, ac + Vector2(0, roundf(2.0 * sin(g.t * 2.0))), 8.0, NodeIcons.COLS[nk])


## 插画框底部压暗带 + 事件名 / 剧情 + 右侧「选择一项」标题与提示
func _event_caption(art: Dictionary, p0: Vector2, cx: float) -> void:
	var touch: bool = bool(lay().touch)
	var dy := -22.0 if touch else 0.0   # 触屏剧情字大一档：事件名上移，给剧情多留一行
	var g0 := Color(0.04, 0.04, 0.043, 0.0)
	var g1 := Color(0.04, 0.04, 0.043, 0.95)
	g.panel_fg.draw_polygon(PackedVector2Array([p0 + Vector2(6, 300), p0 + Vector2(554, 300), p0 + Vector2(554, 492), p0 + Vector2(6, 492)]), PackedColorArray([g0, g0, g1, g1]))
	var ew0 := UI.en(g.panel_fg, g.font, p0 + Vector2(92, 366 + dy), "EVENT", 12, Color(0.6, 0.59, 0.56), 3.0)
	UI.text(g.panel_fg, g.font, p0 + Vector2(92 + ew0 + 6, 366 + dy), "·  " + NodeIcons.NAMES[event_node_kind()], 12, Color(0.6, 0.59, 0.56))
	var em := p0 + Vector2(54, 400 + dy)
	var emb: Array = []
	for pl in art.emblem:
		var o2 := PackedVector2Array()
		for q in pl:
			o2.append(em + q)
		emb.append(o2)
	UI.curly_emblem(g.panel_fg, emb, em, 24.0, Color(0.18, 0.72, 1.0))
	if Loc.on():   # 外文长：不出插画框（docs/276 §16.7）
		UI.at_w(g.panel_fg, serif, p0 + Vector2(92, 408 + dy - serif.get_ascent(28)), g.panel_title_text, 28, Color.WHITE, 450.0, "la", UI.fs(10))
	else:
		g.panel_fg.draw_string(serif, p0 + Vector2(92, 408 + dy), UI.Loc.s(g.panel_title_text), HORIZONTAL_ALIGNMENT_LEFT, -1, 28, Color.WHITE)
	if panel_sub_text != "":
		if Loc.on():   # 外文长：从事件名下排到插画底边，放不下多缩几档，不截断
			var top: float = 424.0 + (dy if touch else 2.0)
			var fl := UI.fit(g.font, panel_sub_text, 446.0, 492.0 - top, EV_SUB_TOUCH + [14, 13, 12, 11] if touch else [13, 12, 11, 10])
			UI.draw_fit(g.panel_fg, g.font, p0 + Vector2(92, top), fl, Color(0.81, 0.79, 0.76))
		elif touch:
			# 触屏：剧情从事件名下到插画底边（约 4 行 13 号的高度），字号取放得下的最大一档
			var fs := UI.fit(g.font, UI.soft(UI.Loc.s(panel_sub_text)), 440.0, 492.0 - (424.0 + dy), EV_SUB_TOUCH)
			UI.draw_fit(g.panel_fg, g.font, p0 + Vector2(92, 424 + dy), fs, Color(0.81, 0.79, 0.76))
		else:
			g.panel_fg.draw_multiline_string(g.font, p0 + Vector2(92, 440), UI.soft(UI.Loc.s(panel_sub_text)), HORIZONTAL_ALIGNMENT_LEFT, 430, 13, 3, Color(0.81, 0.79, 0.76), UI.BRK)
	# 右侧标题
	var sq := ev_squeezed()
	var col_top: float = EV_COL_TOP if touch else (EV_STAGE_COL if sq else g.panel_scroll.offset_top)   # 设计坐标：选项列顶边 196，标题在它上方
	var L: Dictionary = lay()
	var tt: float = float(L.ev_title_dy)   # 触屏标题再贴近选项列 12，不压到顶栏的威胁等级行
	UI.en(g.panel_fg, g.font, Vector2(cx + 20, col_top - (46.0 if sq else 54.0) + tt), "EVENT  ·  CHOOSE ONE", 12, Color(0.6, 0.59, 0.56), 4.0)
	g.panel_fg.draw_string(serif, Vector2(cx + 20, col_top - 18.0 + tt), UI.Loc.s("选择一项"), HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color(0.925, 0.91, 0.882))
	var hint := "←→ 选择 · Ⓐ 确认" if Pad.using else ("点击选项" if Pad.touch else "点击选项，或按 1–%d" % g.choices.size())
	if confirm_on():   # 选中再确定（choose）
		hint = "←→ 选中 · Ⓐ 确定" if Pad.using else ("点击选项选中，再点一次确定" if Pad.touch else "点击或按 1–%d 选中，再点一次或按 Enter 确定" % g.choices.size())
	var hy: float = col_top + minf(ev_bars_h, g.panel_scroll.size.y) + (20.0 if touch else 6.0)   # 触屏：基线落在选项列下方，不压最后一条
	if (Loc.on() or sq) and not touch:   # 外文提示长，放选项列下面会压到底栏的指挥读数：写在「选择一项」右边（docs/276 §16.7）；中文界面放大时同
		var hx: float = cx + 20.0 + serif.get_string_size(Loc.s("选择一项"), HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x + 24.0
		var hw: float = cx + 12.0 + _ev_vis(596.0) - (0.0 if _ev_vis(596.0) >= 596.0 else 16.0) - hx   # 右端对齐选项列；列伸出屏幕时离屏幕边 16
		var hf := UI.fit_rows(g.font, hint, int(L.ev_hint_fs), hw, 2)
		UI.draw_rows(g.panel_fg, g.font, Vector2(hx, col_top - 18.0 + tt - (hf.lines.size() - 1) * float(hf.lh)), hf, Color(0.55, 0.54, 0.52), HORIZONTAL_ALIGNMENT_RIGHT, hw)
		return
	UI.text(g.panel_fg, g.font, Vector2(cx + 20, hy), hint, int(L.ev_hint_fs), Color(0.55, 0.54, 0.52))


## 当前事件的插画（没有对应图返回 null，退回墨色底 + 节点图标）
func event_cg() -> Texture2D:
	var key: String = g.endg.cg_key() if g.endg != null else ""
	if key != ev_cg_key:
		ev_cg_key = key
		ev_cg = null
		var path := "res://art/event_cg/%s/%s.webp" % ["web" if OS.has_feature("web") else "hi", key]
		if key != "" and ResourceLoader.exists(path):
			ev_cg = load(path)
	return ev_cg


func release_event_cg() -> void:
	ev_cg = null
	ev_cg_key = ""


## 事件插画里的节点图标：安全屋是「安全的角落」，其余都是「不期而遇」
func event_node_kind() -> String:
	return "rest" if g.endg != null and g.endg.opened_id == "rest" else "incident"


## 墨点 / 笔触多边形平移到插画框里；超出框的部分交给撕纸边外的暗底盖住（这里只做平移）
func offset_poly(p: PackedVector2Array, o: Vector2, _clip: PackedVector2Array) -> PackedVector2Array:
	var out := PackedVector2Array()
	for q in p:
		out.append(o + Vector2(clampf(q.x, 2.0, 558.0), clampf(q.y, 2.0, 498.0)))
	return out


## quiet：不播升级音效（「更换队友」画面进出，progression.open_swap / cancel_swap）
func show_choices(title: String, opts: Array, kind: String, sub := "", quiet := false) -> void:
	g.choices = opts
	g.choice_kind = kind
	sel_reset()
	if kind == "event":
		ev_shown_t = UM.now()
	g.nav_sel = 0
	for k in opts.size():
		if not opts[k].get("disabled", false):
			g.nav_sel = k
			break
	if kind != "event":
		release_event_cg()
	g.prefetch_ops(opts.filter(func(o): return str(o.get("kind", "")) == "recruit").map(func(o): return str(o.get("id", ""))))   # 候选干员帧条分帧预读（game.prefetch_ops）
	g.prefetch_show(opts)
	g.state = Game.S.CHOICE
	g.panel_title_text = title
	panel_sub_text = sub
	if sub == "":
		if kind == "relic":
			panel_sub_text = "从发现的藏品中挑选一件带走"
		elif opts.size() > 0 and opts.all(func(o): return o.get("kind", "") == "recruit"):
			panel_sub_text = "挑选一名干员加入编队"   # 纯招募；升级界面混一张招募卡仍写「选择一项强化」
		elif kind != "event":
			panel_sub_text = "选择一项强化"
		# 入队加成（docs/83）：用户 10-13 定不再逐张写在招募卡上，三选一里有招募卡时在标题说明行写一次（数字读 balance.json squad 段；
		# 台阶已封顶不再加成时不写）。混有单张招募卡的升级界面也写在这里：带实际数字、不占卡片空间，比给卡片加角标更清楚
		if kind != "event" and opts.any(func(o): return o.get("kind", "") == "recruit" and not o.get("swap", false)):   # 满员换人卡不加台阶
			var jb: String = g.squad.join_bonus_text()
			if jb != "":
				panel_sub_text += " · " + jb
	decline_btn.visible = false
	if not quiet:
		Sfx.play("relic" if kind == "relic" else "levelup", -2.0, 1.0, 0.0)
	for c in g.panel_box.get_children():
		c.queue_free()
	for c in g.panel_col.get_children():
		c.queue_free()
	row_h = 0.0
	fit_row(0 if kind == "event" else opts.size())
	g.panel_box.add_theme_constant_override("separation", int(row_sep))   # 商店会改间距，这里每次按本次张数重设
	var L: Dictionary = lay()
	detail_i = -1
	for a in Cfg.dev_args():   # --carddetail=<n>（截图验收）：打开时直接展开第 n 张卡的详情
		if a.begins_with("--carddetail="):
			detail_i = int(a.substr(13))
		elif a.begins_with("--cardsel="):   # 截图验收：打开时直接选中第 n 张（选中再确定的画法）
			sel_i = int(a.substr(10))
	var briefs: bool = L.phone and kind != "event" and kind != "cross"   # 手机：卡上只写一句核心效果
	var row_cards: bool = kind != "event" and kind != "cross"
	if L.phone and kind != "event":
		# 手机横屏：卡高固定（不再按最长说明加高，10-26 实机挤满），只是缩放后整块放不下时按画面高收一点
		var max_h: float = (g.panel.size.y - HEADER_H - 12.0) / (CARD_SCALE_PHONE * row_k)
		row_h = minf(card_h(), maxf(DESC_PAD_PHONE + 90.0, max_h))
	layout(kind)
	motion.start(kind, opts)
	var ev := kind == "event"
	var ev_cards: Array = []
	ev_bars_h = 0.0
	# 事件选项条：桌面与触屏同一版式（596×100 起、说明两行起，多一行加高一行；放不下整列可滚动）。说明字号桌面 13 → 12、触屏 15 → 13
	var ev_sizes: Array = EV_DESC_TOUCH if L.touch else [13, 12]
	var ph := false
	var ev_w := 596.0
	var ev_dw := 460.0 if L.touch else 420.0   # 触屏不画右侧序号，说明多 40 宽
	if ev and _ev_vis(ev_w) < ev_w:
		ev_dw = minf(ev_dw, _ev_vis(ev_w) - 150.0)   # 说明右边留给序号
	var ev_h0 := 100.0
	var ev_base_lines := 2
	for i in opts.size():
		var o: Dictionary = opts[i]
		var display_desc := option_description(o)
		var card := Button.new()
		card.set_meta("full_desc", display_desc)
		if str(o.get("full", o.get("desc", ""))) != str(o.get("desc", "")):
			# 卡面只写本编队相关的部分（relic_fx.squad_desc，10-28）：完整规则进悬停 / 详情
			var of := o.duplicate()
			of.desc = o.full
			card.set_meta("full_desc", option_description(of))
			card.set_meta("squad_cut", true)
			card.set_meta("face_desc", display_desc)   # 统一紧凑版式重排时用卡面这段，不用完整规则
		if briefs or (row_cards and is_op_card(o)):
			# 一句话（手机全部卡；电脑 / 平板只有干员卡，10-26 用户「干员相关卡别再细说技能」）。完整说明：手机 / 平板点「详情」，电脑悬停
			var hl := headline(o)
			var bf := hl if hl != "" else (str(o.brief) if str(o.get("brief", "")) != "" else brief(display_desc))   # 11-01 docs/211 D5：数据里手写的 brief 优先
			if Loc.on() and hl == "":   # 外文：按卡面真放得下多少取第一句，不按字数（docs/276 §16.7）
				var box_h: float = row_h - DESC_PAD_PHONE if row_h > 0.0 else DESC_H_DESK_C
				var box_w: float = card_w - 2.0 * (PAD_X_PHONE if row_h > 0.0 else 20.0)
				var szs: Array = BRIEF_SIZES_PHONE if briefs else DESC_SIZES_DESK
				var part := ""
				if o.get("branch", false) and str(o.get("brief", "")).contains("\n"):   # 二选一预告卡：先按两条路线名排版，效果写不写得下最后再看（_thin_loc）
					var routes: Array = Array(display_desc.split("\n").slice(0, str(o.brief).split("\n").size())).map(func(t): return Loc.s(str(t)).strip_edges())
					card.set_meta("routes", routes)
					part = "\n".join(routes.map(route_name))
				else:
					var src: String = str(o.brief) if str(o.get("brief", "")) != "" else display_desc
					var fits := func(t): return UI.fit(g.font, t, box_w, box_h, szs).fit
					part = UI.face_text(src, fits, briefs)
					if not UI.face_whole(src, part):   # 只写得到逗号：收窄的字体（_thin_loc）写得全第一句就用它；两种都写不下一段完整的，用译表里的短句
						var thin := UI.face_text(src, func(t): return UI.fit(UI.slim(g.font, UI.fs(int(szs[-1]))), t, box_w, box_h, [szs[-1]]).fit, briefs)
						if UI.face_whole(src, thin):
							part = thin
						elif part == "" and thin == "":
							part = short_text(display_desc, fits, briefs)
				if part != "":
					bf = part
			card.set_meta("brief", bf)
			card.set_meta("more", Loc.s(bf) != Loc.s(display_desc).strip_edges() or card.has_meta("squad_cut"))
			display_desc = bf
			if hl.begins_with("解锁") and hl.contains(" · "):
				display_desc = hl.replace(" · ", "\n")   # 精英化卡：技能名单独一行，不在名字中间折行（11-01 巡检：手机「囚 / 徒困境」「扫 / 射模式」）
		card.custom_minimum_size = Vector2(ev_w, ev_h0) if ev else Vector2(card_w, row_h if row_h > 0.0 else card_h())
		if L.touch and not ev:
			card.set_meta("phone", true)
		card.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		card.focus_mode = Control.FOCUS_NONE
		var empty := StyleBoxEmpty.new()
		for st in ["normal", "hover", "pressed", "disabled", "focus"]:
			card.add_theme_stylebox_override(st, empty)
		card.set_meta("born", Time.get_ticks_msec() + i * 70)
		card.set_meta("oy", 60.0)
		card.set_meta("lift", 0.0)
		if ev:
			card.set_meta("bar", true)
			card.mouse_filter = Control.MOUSE_FILTER_PASS   # 滚轮 / 触屏拖动往上传给 panel_scroll（Button 缺省 STOP 会把滚轮吃掉）
		card.modulate.a = 0.0
		card.draw.connect((draw_event_bar if ev else (draw_node_card if kind == "cross" else draw_card)).bind(card, o, i))
		card.mouse_entered.connect(func(): Sfx.play("ui_move", -6.0); card.queue_redraw())
		card.mouse_exited.connect(card.queue_redraw)
		if L.touch:
			# 点「详情」看完整说明，点别处照常选；more 在下面排版后才定（手机招募卡缩到 15 还放不下才给详情），按下时再看
			card.pressed.connect(func():
				if card.get_meta("more", false):
					_phone_press(card, i)
				elif not detail_close():
					choose(i))
		else:
			card.action_mode = BaseButton.ACTION_MODE_BUTTON_PRESS   # 电脑：按下就生效，不等松开
			card.pressed.connect(choose.bind(i))
		# 说明文字：创建时按宽度排好版（放不下先缩字号）。选卡卡片三行还放不下就切紧凑布局——
		# 图标缩小、名字上移，把位置让给说明；事件选项条则按行数加高
		if ev:
			var dw_i: float = ev_dw if ev_skin() == null else ev_skin().text_w(g, o, _ev_vis(ev_w), ev_dw)   # 萨米的条右边有图标和「确定这么做？」
			var fe := UI.fit(g.font, display_desc, dw_i, 4.0 * g.font.get_height(UI.fs(int(ev_sizes[0]))), ev_sizes)
			if Loc.on() and not fe.fit:   # 外文四行还放不下：多给几行写全，条跟着加高（docs/276 §16.7）
				fe = UI.fit(g.font, display_desc, dw_i, 8.0 * g.font.get_height(UI.fs(int(ev_sizes[0]))), [ev_sizes[-1]])
			card.set_meta("fit", fe)
			card.custom_minimum_size.y = ev_h0 + maxf(0.0, fe.lines.size() - ev_base_lines) * float(fe.lh)
			if Loc.on():
				var evl := _ev_lay(o, _ev_vis(ev_w))
				card.set_meta("evl", evl)
				card.custom_minimum_size.y = maxf(card.custom_minimum_size.y + evl.extra, float(evl.dy) + float(fe.h) + 6.0)   # 触屏字大：两行说明的末行也要在条里
			ev_bars_h += card.custom_minimum_size.y + (10.0 if ph else 14.0)
			ev_cards.append(card)
		else:
			# 触屏说明字先试大 2 号，放不下再退回原字号（紧凑布局同理）
			var f0 := UI.fit(g.font, display_desc, card_w - 40.0, 60.0 if Pad.touch_ui() else DESC_H_DESK, [15, 14, 13, 12] if Pad.touch_ui() else DESC_SIZES_DESK)
			# 非紧凑布局的说明区实际只容两行（第三行会压到下面的流派 / 影响标签行；中文不会排到三行所以没暴露）：英文超过两行就切紧凑布局
			var compact: bool = not f0.fit or (Loc.on() and (f0.lines.size() > 2 or card.has_meta("routes")))   # 日文也比中文长：同英文；路线预告卡要写两条，一律紧凑
			if L.touch:
				# 手机：说明字比图标要紧——一律紧凑布局（图标 64 在 84、名字 160、说明 176 起到标签行上方），字 20 起、最小 15
				compact = true
				if row_h > 0.0:
					var dh := row_h - DESC_PAD_PHONE
					var dw := card_w - 2.0 * PAD_X_PHONE
					if o.kind == "recruit":
						# 招募卡整段简介：先按这张自己排（下面整组统一字号 / 行距时重排，_even_recruit_phone）
						f0 = _recruit_fit(display_desc, dw, dh)
						card.set_meta("intro_box", [display_desc, dw, dh])
					else:
						f0 = UI.fit(g.font, display_desc, dw, dh, BRIEF_SIZES_PHONE if briefs else DESC_SIZES_PHONE)
						card.set_meta("brief_box", [display_desc, dw, dh, BRIEF_SIZES_PHONE if briefs else DESC_SIZES_PHONE])
					card.set_meta("roomy", true)
					if not f0.fit:
						card.set_meta("more", true)   # 缩到 15 还放不下：给「详情」键，点开看全文
				else:
					f0 = UI.fit(g.font, display_desc, card_w - 40.0, card_h() - 176.0 - 53.0 - 4.0, DESC_SIZES_PHONE)
			elif compact:
				f0 = UI.fit(g.font, display_desc, card_w - 40.0, 108.0 if Pad.touch_ui() else DESC_H_DESK_C, [15, 14, 13, 12, 11] if Pad.touch_ui() else DESC_SIZES_DESK)
			card.set_meta("fit", f0)
			card.set_meta("desc_text", display_desc)   # 卡面实际写的那段（一句话 / 本编队部分 / 全文），整排重排版时用
			card.set_meta("compact", compact)
			# 作用对象标签（影响编队里的哪些干员）；一行放不下会收成「+N」，悬停提示里列全
			var chips: Array = [] if kind == "cross" else Affects.chips(g, o)
			if o.kind == "recruit" and not o.get("swap", false):
				var nl: int = g.progression.affinity.recruit_link_count(str(o.id))
				var syn: Array = g.progression.affinity.synergy_names(str(o.id)) if g.progression.affinity.ui_on() else []
				if not syn.is_empty():   # 连携技（docs/160；12-04 docs/434 §对比 2）：卡面直接写出能和谁连携，悬停列连携名
					chips = [["与%s连携" % Loc.list(syn), UI.CYAN]] + chips
				if nl > 0:
					chips = [["联动 %d" % nl, UI.GOLD]] + chips   # 和已持有藏品 / 在队干员的联动，详情在悬停提示
				if nl > 0 or not syn.is_empty():
					card.set_meta("links", g.progression.affinity.recruit_lines(str(o.id)))
					if L.touch:
						card.set_meta("more", true)   # 手机没有悬停：简介放得下也给「详情」键，点开看联动 / 连携
				if Bond.ui_on():   # 羁绊（docs/217）：搭档已在队的点亮，没在队的灰显
					var ids: Array = g.squad.ops.map(func(p): return str(p.id))
					for bt in Bond.tags_for(str(o.id), ids):
						chips.append(["羁绊 · " + str(bt[0]) + ("：" + str(bt[2]) if str(bt[2]) != "" else ""), UI.GOLD if bt[1] else Bond.DIM])
			if Loc.on() and L.touch:
				card.set_meta("nm", Loc.s(str(g.RL[o.id].name if o.kind == "relic" else o.name)))
			card.set_meta("affects", chips)
			card.set_meta("chips_cut", not UI.chip_fits(g.font, chips, card_w - (2.0 * PAD_X_PHONE if row_h > 0.0 else 32.0)))
		(g.panel_col if ev else g.panel_box).add_child(card)
	if Loc.on() and not ev:
		_whole_loc()
	elif Loc.on() and not L.touch:
		_ev_squeeze(ev_cards)
	# 同一组卡统一版式（10-23 用户：三张招募卡并排时小人同高）：有一张要紧凑，全组都用紧凑，图标 / 脚底在同一高度
	if not ev and not L.touch:
		var cards: Array = g.panel_box.get_children().filter(func(c): return c is Button and c.has_meta("compact"))
		if cards.any(func(c): return c.get_meta("compact")):
			for c in cards:
				if not c.get_meta("compact"):
					c.set_meta("compact", true)
					c.set_meta("fit", UI.fit(g.font, c.get_meta("desc_text", ""), card_w - 40.0, 108.0 if Pad.touch_ui() else DESC_H_DESK_C, [15, 14, 13, 12, 11] if Pad.touch_ui() else DESC_SIZES_DESK))
		if not Pad.touch_ui():
			_even_desk(cards)
	if not ev and L.touch:
		_even_recruit_phone()
		_even_brief_phone()
	if Loc.on() and not ev:
		_thin_loc()
		_name_up()
	g.panel.visible = true
	g.panel_fg.queue_redraw()


## 外文名字缩到八成还超出 w 时折成的两行；一行放得下返回 {}（docs/276 §16.7）
func _name_two(nm: String, n0: int, w: float) -> Dictionary:
	var nfont: Font = UI.name_font(g.font)
	if nfont.get_string_size(nm, HORIZONTAL_ALIGNMENT_LEFT, -1, UI.fs(ceili(n0 * 0.8))).x <= w:
		return {}
	var hi := UI.fs(ceili(n0 * 0.85))
	var nf := UI.rows_px(nfont, nm, hi, w, 2, UI.fs(10), true)
	if not nf.fit or nf.get("cut", false) or nf.size < ceili(hi * 0.85):   # 两行也排不下：换收窄的字体
		nf = UI.rows_any(nfont, nm, hi, w, 2, UI.fs(10))
	return nf


## 外文手机卡：一排里有名字折两行的，整排的小人和光环上移 6，首行不碰脚（docs/276 §16.7）
func _name_up() -> void:
	var cs: Array = g.panel_box.get_children().filter(func(c): return c is Button and not c.is_queued_for_deletion() and c.has_meta("nm"))
	if cs.any(func(c): return not _name_two(str(c.get_meta("nm")), 24 if c.has_meta("brief") else 22, card_w - 2.0 * (PAD_X_PHONE if c.get_meta("roomy", false) else 10.0) - 8.0).is_empty()):
		for c in cs:
			c.set_meta("name_up", 6.0)


## 外文：说明缩到最小一档仍放不下的卡，卡面只写放得下的整句（全文悬停 / 点「详情」看），不在句子中间写「…」（docs/276 §16.7）
func _whole_loc() -> void:
	for c in g.panel_box.get_children():
		if not (c is Button) or c.is_queued_for_deletion() or c.has_meta("routes") or c.get_meta("fit", {}).get("fit", true):
			continue
		var bx: Array
		if c.has_meta("intro_box"):
			bx = c.get_meta("intro_box") + [RECRUIT_SIZES_PHONE]
		elif c.has_meta("brief_box"):
			bx = c.get_meta("brief_box")
		elif c.has_meta("desc_text"):
			bx = [c.get_meta("desc_text"), card_w - 40.0, 108.0 if Pad.touch_ui() else DESC_H_DESK_C, [15, 14, 13, 12, 11] if Pad.touch_ui() else DESC_SIZES_DESK]
		else:
			continue
		var t := UI.face_text(str(bx[0]), func(x): return UI.fit(g.font, x, bx[1], bx[2], bx[3]).fit)
		if t == "":
			continue
		if not UI.face_whole(str(bx[0]), t):   # 只写得到逗号，收窄的字体写得全第一句：留给 _thin_loc
			var tf := UI.slim(g.font, UI.fs(int(bx[3][-1])))
			if UI.face_whole(str(bx[0]), UI.face_text(str(bx[0]), func(x): return UI.fit(tf, x, bx[1], bx[2], [bx[3][-1]]).fit)):
				continue
		if str(c.get_meta("full_desc", "")) == "":
			c.set_meta("full_desc", str(bx[0]))
		c.set_meta("squad_cut", true)   # 电脑：悬停给完整说明
		c.set_meta("desc_text", t)
		for k in ["intro_box", "brief_box"]:
			if c.has_meta(k):
				var b2: Array = c.get_meta(k).duplicate()
				b2[0] = t
				c.set_meta(k, b2)
				c.set_meta("more", true)
		c.set_meta("fit", UI.fit(g.font, t, bx[1], bx[2], bx[3]))


## 外文：最小一档还写不下一整句的卡，说明换收窄的字体再排一遍，能多写一两成（docs/276 §16.7）
func _thin_loc() -> void:
	for c in g.panel_box.get_children():
		if not (c is Button) or c.is_queued_for_deletion():
			continue
		if c.has_meta("routes"):
			var phone: bool = c.has_meta("brief_box")
			c.set_meta("fit", _routes_fit(c.get_meta("routes"), card_w - 2.0 * (PAD_X_PHONE if phone else 20.0), row_h - DESC_PAD_PHONE if phone else (DESC_H_DESK_C if c.get_meta("compact") else DESC_H_DESK), BRIEF_SIZES_PHONE if phone else DESC_SIZES_DESK))
			c.set_meta("more", true)
			continue
		if c.get_meta("fit", {}).get("fit", true):
			continue
		var w: float = card_w - 40.0
		var h: float = 108.0 if Pad.touch_ui() else DESC_H_DESK_C
		var sizes: Array = [15, 14, 13, 12, 11] if Pad.touch_ui() else DESC_SIZES_DESK
		var t := str(c.get_meta("desc_text", ""))
		for k in ["brief_box", "intro_box"]:
			if c.has_meta(k):
				var b: Array = c.get_meta(k)
				t = str(b[0])
				w = b[1]
				h = b[2]
				sizes = b[3] if b.size() > 3 else RECRUIT_SIZES_PHONE
		if t == "":
			continue
		var tf := UI.slim(g.font, UI.fs(int(sizes[-1])))
		var ok := func(x): return UI.fit(tf, x, w, h, [sizes[-1]]).fit
		if not ok.call(t):
			var p := UI.face_text(t, ok, c.has_meta("brief_box"))
			if p == "":
				p = short_text(str(c.get_meta("full_desc", t)), ok, c.has_meta("brief_box"))
			t = p if p != "" else UI.cut_words(t, ok)
			c.set_meta("squad_cut", true)   # 电脑悬停、手机点「详情」看完整说明
			c.set_meta("more", true)
		var f := UI.fit(tf, t, w, h, [sizes[-1]])
		f.font = tf
		c.set_meta("fit", f)


## 外文「选择成长路线」预告卡：两条路线都要看得到，路线名写全（docs/276 §16.7；character.branch_lines 的短写按 18 个字截，英文只剩半个词）。
## 从详到简挑第一种放得下的：「名字：效果」整句 → 效果写到逗号 → 效果按词截 → 只写两个名字。各种都先正体、再收窄体；短的那条用不完的行让给长的
func _routes_fit(lines: Array, w: float, h: float, sizes: Array) -> Dictionary:
	var sz: int = sizes[-1]
	var fonts: Array = [[g.font, sizes], [UI.slim(g.font, UI.fs(sz)), [sz]]]
	var res := {}
	for q in fonts:
		res = UI.fit(q[0], "\n".join(lines), w, h, q[1])
		res.font = q[0]
		if res.fit:
			return res
	for whole in [true, false]:
		for q in fonts:
			var lh: float = UI.fit(q[0], "A", w, h, [sz]).lh
			var rows := int((h + 1.0) / lh)
			var need: Array = lines.map(func(s): return UI.fit(q[0], s, w, 9999.0, [sz]).lines.size())
			var give: Array = need.map(func(n): return mini(n, rows / lines.size()))
			for i in give.size():
				give[i] += mini(need[i] - give[i], rows - give.reduce(func(a, b): return a + b))
			var out: Array = []
			for i in give.size():
				var rh: float = lh * give[i] + 1.0
				var ok := func(t): return UI.fit(q[0], t, w, rh, [sz]).fit
				out.append("" if give[i] < 2 and need[i] > 1 else _route_part(lines[i], ok, whole))
			if "" in out:
				continue
			res = UI.fit(q[0], "\n".join(out), w, h, q[1])
			res.font = q[0]
			if res.fit:
				return res
	for q in fonts:
		res = UI.fit(q[0], "\n".join(lines.map(route_name)), w, h, q[1])
		res.font = q[0]
		if res.fit:
			return res
	return res


## 一条路线的「名字：效果」缩到 ok（whole = 只收在标点处，不按词截）；名字以外剩不下几个字就返回 ""（只写名字，不留半句）
func _route_part(s: String, ok: Callable, whole: bool) -> String:
	if ok.call(s):
		return s
	var nm := route_name(s)
	for t in [UI.face_text(s, ok, true)] + ([] if whole else [UI.cut_words(s, ok)]):
		if t.begins_with(nm) and t.length() >= nm.length() + (12 if not Loc.ja() else 8) and ok.call(t):
			return t
	return ""


## 「名字：效果」那一行开头的路线名（带引号）；名字里的撇号（Kal'tsit's）不算收尾
static func route_name(s: String) -> String:
	var a := s.left(1)
	if a in ["「", "『", "“", "‘", "'", "\""]:
		var e: String = {"「": "」", "『": "』", "“": "”", "‘": "’"}.get(a, a)
		var k := s.find(e, 1)
		while k > 0 and e in ["'", "’"] and k + 1 < s.length() and s[k + 1].to_upper() != s[k + 1].to_lower():
			k = s.find(e, k + 1)
		if k > 0:
			return s.left(k + 1)
	for e in [": ", "："]:
		var k2 := s.find(e)
		if k2 > 0:
			return s.left(k2)
	return s


## 外文：第一句怎么都放不下的说明，译表里另写了短句（short:<原文> 行）就用它；没有返回 ""（docs/276 §16.7）
static func short_text(desc: String, ok: Callable, one := false) -> String:
	var t := Loc.brief_of(desc.strip_edges())
	if t != "" and not one:
		t += " " + UI._WJ + "…"
	return t if t != "" and ok.call(t) else ""


## 电脑同一排卡的说明统一字号（11-01 docs/211 D12：以前各卡各自缩，同排 13 / 12 / 11 混着）：取全排都放得下的最大一档，
## 都放不下用最小一档（截断的那张悬停看全文）
func _even_desk(cards: Array) -> void:
	if cards.size() < 2:
		return
	var texts: Array = cards.map(func(c): return [c, c.get_meta("desc_text", ""), DESC_H_DESK_C if c.get_meta("compact") else DESC_H_DESK])
	for sz in DESC_SIZES_DESK:
		var fits: Array = texts.map(func(t): return UI.fit(g.font, str(t[1]), card_w - 40.0, float(t[2]), [sz]))
		if fits.all(func(f): return f.fit) or sz == DESC_SIZES_DESK[-1]:
			for k in texts.size():
				texts[k][0].set_meta("fit", fits[k])
			return


## 手机招募卡的整段简介（10-30 用户写定，最长 40 字）：从大到小试 RECRUIT_SIZES_PHONE，others（同屏各卡）全部放得下就用这一档。
## 都放不下返回最小一档的排版（截断，调用方给「详情」）
func _recruit_fit(text: String, dw: float, dh: float, others: Array = []) -> Dictionary:
	var last := {}
	for sz in RECRUIT_SIZES_PHONE:
		for gp in RECRUIT_GAPS_PHONE:
			last = UI.fit(g.font, text, dw, dh, [sz], gp)
			if last.fit and others.all(func(b): return UI.fit(g.font, str(b[0]), float(b[1]), float(b[2]), [sz], gp).fit):
				return last
	return last


## 同一屏的手机招募卡用同一字号（并排时说明不一会儿大一会儿小）：取全组都放得下的最大一档
func _even_recruit_phone() -> void:
	var cards: Array = g.panel_box.get_children().filter(func(c): return c is Button and c.has_meta("intro_box"))
	if cards.size() < 2:
		return
	var boxes: Array = cards.map(func(c): return c.get_meta("intro_box"))
	for c in cards:
		var b: Array = c.get_meta("intro_box")
		var f := _recruit_fit(str(b[0]), float(b[1]), float(b[2]), boxes)
		c.set_meta("fit", f)
		c.set_meta("more", c.get_meta("more", false) or not f.fit)


## 同一屏的手机卡说明用同一字号（11-06：以前各卡各自缩，同排一张 18 一张 15）：取全组都放得下的最大一档；
## 都放不下用最小一档，放不下的那张照旧给「详情」
func _even_brief_phone() -> void:
	var cards: Array = g.panel_box.get_children().filter(func(c): return c is Button and c.has_meta("brief_box"))
	if cards.size() < 2:
		return
	var sizes: Array = cards[0].get_meta("brief_box")[3]
	for sz in sizes:
		var fits: Array = cards.map(func(c):
			var b: Array = c.get_meta("brief_box")
			return UI.fit(g.font, str(b[0]), float(b[1]), float(b[2]), [sz]))
		if fits.all(func(f): return f.fit) or sz == sizes[-1]:
			for k in cards.size():
				cards[k].set_meta("fit", fits[k])
				cards[k].set_meta("more", cards[k].get_meta("more", false) or not fits[k].fit)
			return


## 手机卡片上的一句核心效果：说明第一行的第一句（到「；」「。」为止），去掉括号里的补充说明；还长于 BRIEF_MAX 字
## 就在冒号 / 逗号处取一个完整的前半句（brief_whole）。招募卡第一句是干员概述，特性看标签行
const BRIEF_MAX := 24
static var _re_paren: RegEx

static func brief(desc: String) -> String:
	if Loc.on() and _has_cjk(desc):   # 译文：整段先译再取一句（先按中文截半句再查表，半句查不到）
		var td := Loc.s(desc)
		if td != desc:
			desc = td
	if Loc.en() and not _has_cjk(desc):
		return _brief_en(desc)
	if Loc.ja() and _has_kana(desc):
		return _brief_ja(desc)
	if Loc.ko() and not _has_cjk(desc):   # 韩文（docs/276 §14）：标点是半角「. 」「; 」「( )」，同英文取第一句
		return _brief_en(desc)
	if _re_paren == null:
		_re_paren = RegEx.create_from_string("（[^）]*）|\\([^)]*\\)")
		_re_digit = RegEx.create_from_string("[0-9]")
		_re_numparen = RegEx.create_from_string("（([^）]*[0-9][^）]*)）")
	var raw: String = desc.strip_edges().split("\n")[0]
	var sent: String = _re_paren.sub(raw, "", true)
	for sep in ["；", "。"]:
		var k := sent.find(sep)
		if k > 0:
			sent = sent.substr(0, k)
	sent = sent.strip_edges()
	# 括号外没有数字、数值全在括号里（「…再落第三波（40% 伤害）」）：留括号里第一个带数字的短语，别把数值整个丢掉
	if _re_digit.search(sent) == null:
		# 只在第一句（括号外第一个「；」/「。」之前）里找：10-28 乌尔比安的一句话拼进了后半句「（最多 10 层）」
		var depth := 0
		var end := raw.length()
		for ci in raw.length():
			var chr := raw[ci]
			if chr == "（" or chr == "(":
				depth += 1
			elif chr == "）" or chr == ")":
				depth = maxi(0, depth - 1)
			elif depth == 0 and (chr == "；" or chr == "。"):
				end = ci
				break
		var m := _re_numparen.search(raw.substr(0, end))
		if m != null:
			for piece in m.get_string(1).split("，"):
				var pc: String = piece.get_slice("；", 0).strip_edges()
				if _re_digit.search(pc) != null:
					sent += "（%s）" % pc
					break
	if sent.length() <= BRIEF_MAX:
		return sent
	# 整句太长：在冒号 / 逗号处找一个完整的前半句——不以「每秒 / 期间 / 的」这类半截词结尾，原句有数字时前半句也要有数字
	# （10-26：水月「病理性依恋·缠缚」以前切成「「囚徒困境」期间每秒」）。都不行就整句（字号由 fit 往下缩）
	var has_num := _re_digit.search(sent) != null
	# 11-01 docs/211 D5 试过「冒号后半句是效果就取后半句」：全部卡里 64 条一句话跟着变，多数变差（「前方 130° 扇形」「每 60 距离 +10%」丢了主语 / 条件），
	# 没采用；前半句只剩条件的卡（水月「强迫性重复」）在数据里手写 brief
	for sep in ["：", "，"]:
		var k := sent.find(sep)
		while k >= 4:
			var head := sent.substr(0, k).strip_edges()
			if head.length() > BRIEF_MAX + 8:
				break
			if brief_whole(head) and (not has_num or _re_digit.search(head) != null):
				if brief_cond_only(head):
					# 11-09：前半句只有条件（「拔刀后 0.4 秒」「每第 3 次刺击」「编队每有 1 名…」），效果全在后半句：再带上后面一段
					var k2 := -1
					for sep2 in ["，", "："]:
						var q := sent.find(sep2, k + 1)
						if q > 0 and (k2 < 0 or q < k2):
							k2 = q
					var ext: String = (sent.substr(0, k2) if k2 > 0 else sent).strip_edges()
					return ext if brief_whole(ext) else sent
				return head
			k = sent.find(sep, k + 1)
	return sent


## 日文一句话（docs/276 §13）：第一句（括号外第一个「。」/「；」之前）去掉括号；括号外没有数字时补上括号里第一个带数字的短语。
## 中文那套「冒号 / 逗号处找前半句」靠中文虚词判断半截，日文不适用——太长交给 fit 缩字号
static func _brief_ja(desc: String) -> String:
	if _re_paren == null:
		_re_paren = RegEx.create_from_string("（[^）]*）|\\([^)]*\\)")
		_re_digit = RegEx.create_from_string("[0-9]")
		_re_numparen = RegEx.create_from_string("（([^）]*[0-9][^）]*)）")
	var raw: String = desc.strip_edges().split("\n")[0]
	var depth := 0
	var end := raw.length()
	for ci in raw.length():
		var chr := raw[ci]
		if chr == "（" or chr == "(":
			depth += 1
		elif chr == "）" or chr == ")":
			depth = maxi(0, depth - 1)
		elif depth == 0 and (chr == "。" or chr == "；"):
			end = ci
			break
	var first := raw.substr(0, end)
	var sent := _re_paren.sub(first, "", true).strip_edges()
	if _re_digit.search(sent) == null:
		var m := _re_numparen.search(first)
		if m != null:
			for piece in m.get_string(1).split("、"):
				if _re_digit.search(piece) != null:
					sent += "（%s）" % piece.strip_edges()
					break
	return sent if sent != "" else raw


static func _has_kana(t: String) -> bool:
	for ch in t:
		var c := ch.unicode_at(0)
		if c >= 0x3041 and c <= 0x30ff:
			return true
	return false


## 一句话是不是完整的：不以半截词结尾（card_desc 回归同一规则）
const BRIEF_WEAK_TAIL := ["每秒", "期间", "的", "时", "中", "内", "与", "和", "并", "对", "在", "被", "将", "使", "及", "或", "把", "向", "从", "为", "让", "且"]
static var _re_digit: RegEx
static var _re_numparen: RegEx


## 一句话只有条件、没有效果（没有 + − × % 数值变化，且以「后 / 时 / 结束 / 起步」收尾、或是「每第 N 次 / 每有 N 名 / 每次 / 每击杀 / 每被」这类计数）
static var _re_cond_tail: RegEx
static var _re_cond_each: RegEx
static var _re_cond_dur: RegEx


static func brief_cond_only(t: String) -> bool:
	if _re_cond_tail == null:
		_re_cond_tail = RegEx.create_from_string("(后|时|结束|起步|之后|距离|后 [0-9]+(\\.[0-9]+)? 秒)$")
		_re_cond_each = RegEx.create_from_string("每(第 ?[0-9]+ ?次|有 ?[0-9]|次|一次|击杀|被)")
		_re_cond_dur = RegEx.create_from_string("^(持续 )?[0-9]+(\\.[0-9]+)? 秒$")
	t = t.strip_edges()
	for m in ["+", "-", "−", "×", "%"]:
		if t.contains(m):
			return false
	# 计数类（「每第 3 次刺击」「编队每有 1 名…干员」）只认不带逗号 / 冒号的短句：「每次格挡时，周围敌人眩晕」本身有效果
	var short: bool = t.length() <= 18 and not t.contains("，") and not t.contains("：")
	for v in ["追加", "攻击", "造成", "回复", "眩晕", "获得", "失去", "射出", "爆炸", "伤害"]:
		if t.contains(v):
			short = false   # 「每第 3 次声浪后追加一次回声」「每次「言」同时攻击 2 个目标」本身有效果
			break
	return _re_cond_tail.search(t) != null or (short and _re_cond_each.search(t) != null) or _re_cond_dur.search(t) != null


static func brief_whole(t: String) -> bool:
	t = t.strip_edges()
	if t.length() < 4:
		return false
	for w in BRIEF_WEAK_TAIL:
		if t.ends_with(w):
			return false
	return true


## 记下选中卡的屏幕矩形（progression.pick 调用；事件选项条、翻节点卡同样适用）
func mark_pick(i: int) -> void:
	var box: BoxContainer = g.panel_col if g.choice_kind == "event" else g.panel_box
	if i < 0 or i >= box.get_child_count() or UM.rm():
		return
	var c := box.get_child(i) as Control
	picked_r = c.get_global_rect()
	picked_t = UM.now()
	# 飞去哪（docs/215 D1）：招募 / 干员培养 / 精英化卡 → 那名干员的编队卡；藏品卡 → 藏品栏；其余（通用强化、事件）→ 队长的编队卡
	var o: Dictionary = g.choices[i] if i < g.choices.size() and g.choices[i] is Dictionary else {}
	picked_to = "relic" if str(o.get("kind", "")) == "relic" else ("op:" + (str(o.id) if str(o.get("kind", "")) == "recruit" else str(o.get("op", ""))) if is_op_card(o) else "op:")


## 余光终点（HUD 设计坐标）：编队卡 = hud_squad 的排法（右下角往左每张 SQ_COL_W，卡底贴 vs.y - 16）的卡上 1/3；藏品栏 = 右上藏品框中部
func _pick_target(vs: Vector2) -> Vector2:
	if picked_to == "relic":
		return Vector2(vs.x - 150.0, 34.0)
	var oid: String = picked_to.substr(3)
	var n: int = maxi(1, g.squad.size())
	var idx := 0
	for j in g.squad.ops.size():
		if str(g.squad.ops[j].id) == oid:
			idx = j
	if g.hud_view.v2.on():
		return g.hud_view.v2.card_rect(Vector2(vs.x - 16.0, vs.y - 16.0), idx).get_center()
	var x: float = vs.x - 16.0 - (n - idx) * HudSquad.SQ_COL_W + (HudSquad.SQ_COL_W - HudSquad.SQ_CARD.x) + HudSquad.SQ_CARD.x / 2.0
	return Vector2(x, vs.y - 16.0 - g.hud_view.squad.card_size().y * 0.66)


## 选中余光（docs/215 D1，11-01 改）：整卡缩成一颗光点飞向编队栏对应头像 / 藏品栏，PICK_GLOW 秒；
## 前 35% 原地收缩（青色薄底 + 亮边），之后光点沿弧线飞过去，到点一圈小光环。原来是在原卡位外扩青框 + 整卡白光，回到战场时像场地上的调试框
func draw_pick_glow(ci: CanvasItem) -> void:
	var e := (UM.now() - picked_t) / PICK_GLOW
	if e < 0.0 or e >= 1.0:
		return
	var r := picked_r
	r.position -= (ci as Control).get_global_rect().position
	var vs: Vector2 = (ci as Control).size
	var to := _pick_target(vs)
	var c0 := r.get_center()
	var sk: float = UI.ease_out(clampf(e / 0.35, 0.0, 1.0))   # 收缩
	var fly: float = clampf((e - 0.2) / 0.8, 0.0, 1.0)
	fly = fly * fly * (3.0 - 2.0 * fly)
	var mid := c0.lerp(to, 0.5) + Vector2(0, -60.0)   # 弧线：二次贝塞尔，中点抬高
	var c := c0.lerp(mid, fly).lerp(mid.lerp(to, fly), fly)
	var sz: Vector2 = r.size.lerp(Vector2(10, 10), sk)
	if sk < 1.0:
		var rr := Rect2(c - sz / 2.0, sz)
		ci.draw_rect(rr, Color(UI.CYAN, 0.16 * (1.0 - sk)))
		ci.draw_rect(rr, Color(UI.CYAN, 0.85 * (1.0 - sk * 0.5)), false, 2.0)
	ci.draw_circle(c, 5.0 + 3.0 * (1.0 - sk), Color(UI.CYAN, 0.35))
	ci.draw_circle(c, 3.0, Color(0.85, 1.0, 1.0, 0.95))
	if fly > 0.0 and fly < 1.0:
		var tail := c0.lerp(mid, fly * 0.7).lerp(mid.lerp(to, fly * 0.7), fly * 0.7)
		ci.draw_line(tail, c, Color(UI.CYAN, 0.5), 2.0, true)
	if e > 0.8:
		var ae: float = (e - 0.8) / 0.2
		ci.draw_arc(to, 6.0 + 20.0 * ae, 0.0, TAU, 24, Color(UI.CYAN, 0.8 * (1.0 - ae)), 2.0, true)


## 干员相关卡（招募 / 干员培养 / 精英化 / 技能进阶）
static func is_op_card(o: Dictionary) -> bool:
	var k: String = str(o.get("kind", ""))
	return k == "recruit" or k == "prog" or (k == "growth" and o.has("op"))


## 干员卡的一句话（10-26 用户：只写「解锁二技能 · <原作技能名>」这样一句）：精英化卡 = 这一阶解锁的技能（精一二技能、精二三技能）；
## 招募卡去掉讲技能的后半句；其余返回空，由 brief() 取说明第一句
const CN_NUM := ["一", "二", "三", "四"]


func headline(o: Dictionary) -> String:
	if str(o.get("kind", "")) == "recruit":
		# 招募卡写的是干员简介（gallery.intro，用户 10-30 逐条写定）：整段照写，不截第一句、不去括号，换行保留
		return option_description(o).strip_edges()
	if str(o.get("kind", "")) != "prog" or int(o.get("elite", 0)) <= 0 or o.get("branch", false):
		return ""
	var op = g.squad.get_op(str(o.get("op", ""))) if g.squad != null else null
	if op == null:
		return ""
	var lv: int = int(o.elite)
	var sk: Dictionary = op.skill_def(lv)
	var nm: String = str(sk.get("name", ""))
	if nm == "" or lv >= CN_NUM.size():
		return ""
	if Loc.en():   # 英文版整句模板（docs/276 §10：不在代码里拼中文句子再翻）；技能名是 ID，显示时单独查表
		return "Unlocks Skill %d · %s" % [lv + 1, Loc.s(nm)]
	if Loc.ja():   # 日文同（docs/276 §13）
		return "スキル%d解放・%s" % [lv + 1, Loc.s(nm)]
	if Loc.ko():   # 韩文同（docs/276 §14）
		return "스킬 %d 해제 · %s" % [lv + 1, Loc.s(nm)]
	return "解锁%s技能 · %s" % [CN_NUM[lv], nm]


## 手机卡片点击：点在右上「详情」上 = 开 / 关这张卡的完整说明；点在别处 = 选这张（详情开着时也照常选）
func _phone_press(card: Button, i: int) -> void:
	if detail_close() or detail_tap(card, i):
		return
	detail_i = -1
	choose(i)


## 外文的说明框放宽、加高过，会盖住旁边的卡和底部的按钮，框自己又不接点击（docs/276 §16.7）：点在框里只收起说明，不选不买，返回 true。
## 中文的框不出自己那张卡，照旧算点卡。选卡、商店的卡和按钮按下时都先问它；手柄按确认不算（手指上次点的位置还留在框里）
var _detail_box := Rect2()   # 这一帧画着的外文说明框（panel_tip 坐标），没画为空
func detail_close() -> bool:
	if detail_i < 0 or Pad.using or not Loc.on() or not _detail_box.has_point(g.panel_tip.get_local_mouse_position()):
		return false
	detail_i = -1
	_detail_box = Rect2()
	Sfx.play("ui_move", -6.0)
	g.panel_tip.queue_redraw()
	return true


## 手机卡片（选卡 / 商店）：这次点击落在「详情」键上（触控区比画出来的大一圈）就开 / 关完整说明并返回 true
func detail_tap(card: Button, i: int) -> bool:
	var dr: Rect2 = card.get_meta("detail_r", Rect2())
	if card.get_meta("more", false) and dr.has_area() and dr.grow(10.0).has_point(card.get_local_mouse_position()):
		detail_i = -1 if detail_i == i else i
		Sfx.play("ui_move", -6.0)
		g.panel_tip.queue_redraw()
		return true
	return false


## 外文「详情」键上的字号（实际像素）：商店窄卡的小键缩到 85%，左边的标签条才写得全（docs/276 §16.7）
func _detail_px(small: bool) -> int:
	return ceili(UI.fs(15) * 0.85) if small else UI.fs(17)


## 「详情」键的宽（标签条让位也用它）。键上的字用正体画：外文按正体量，不然字尾压到箭头
func detail_chip_w(small := false) -> float:
	var pad := 28.0 if small else 34.0
	if Loc.on():
		return g.font.get_string_size(Loc.short("详情") if small else Loc.s("详情"), HORIZONTAL_ALIGNMENT_LEFT, -1, _detail_px(small)).x + pad   # 小键（商店卡）用短写，给左边的标签让位
	return UI.cwidth(g.font, "详情", 15 if small else 17) + pad


## 外文的左上标签给右上角的「详情」键 / 序号让位，room = 标签最宽多少（docs/276 §16.7）：放不下先去掉和英文小标说同一件事的前半段
## （「招募 · 医疗」→「医疗」，英文小标 RECRUIT 已经说了），再缩字；一行放不下的后半段写到标签条下面、图标左边（low_w = 那里多宽），
## 没有前半段的（成长线的名字）不写英文小标、只写译名；都不行只留英文小标。返回 [英文小标, 译名, 字号, 下面一行]
func _fit_tag(tag: Array, room: float, low_w: float) -> Array:
	var en_s: String = tag[0]
	var cn: String = tag[1]
	var half := en_s != "" and cn.contains(" · ")
	if half and UI.strip_width(g.font, en_s, cn, 12) > room:
		cn = cn.substr(cn.find(" · ") + 3)
	for sz in [12, 11, 10]:
		if UI.strip_width(g.font, en_s, cn, sz) <= room:
			return [en_s, cn, sz, ""]
	if en_s == "":
		return ["", cn, 10, ""]
	if cn != "" and not half and UI.strip_width(g.font, "", cn, 12) <= room:
		return ["", cn, 12, ""]
	return [en_s, "", 12, cn if half and tag[2] == "" and UI.strip_width(UI.slim(g.font, UI.fs(10)), "", cn, 10) <= low_w else ""]


## 手机卡片右上的「详情」键（开着时青底、箭头朝下）；small = 商店窄卡用小一号
func draw_detail_chip(card: Button, r: Rect2, i: int, small := false) -> void:
	var on: bool = detail_i == i
	var fs := 15 if small else 17
	var dw := detail_chip_w(small)
	var dh := 28.0 if small else 32.0
	var dr := Rect2(r.position + Vector2(r.size.x - dw - (6.0 if small else 10.0), 6.0 if small else 8.0), Vector2(dw, dh))
	card.set_meta("detail_r", dr)
	card.draw_rect(dr, UI.CYAN if on else Color(UI.STEEL.r, UI.STEEL.g, UI.STEEL.b, 0.45))
	card.draw_rect(dr, Color(UI.CYAN, 0.9 if on else 0.5), false, 1.0)
	var ink := Color(0.04, 0.07, 0.09) if on else Color.WHITE
	if Loc.on() and small:
		card.draw_string(g.font, dr.position + Vector2(8, dh / 2.0 + _detail_px(true) * 0.36), Loc.short("详情"), HORIZONTAL_ALIGNMENT_LEFT, -1, _detail_px(true), ink)
	else:
		UI.text(card, g.font, dr.position + Vector2(8 if small else 10, dh / 2.0 + fs * 0.4), "详情", fs, ink)
	var ax := dr.end.x - (11.0 if small else 14.0)
	var ay := dr.get_center().y
	var tri := PackedVector2Array([Vector2(ax - 5, ay - 5), Vector2(ax + 1, ay), Vector2(ax - 5, ay + 5)]) if not on else PackedVector2Array([Vector2(ax - 6, ay - 3), Vector2(ax + 2, ay - 3), Vector2(ax - 2, ay + 3)])
	card.draw_colored_polygon(tri, ink)


## 按技能的真实手动属性和当前身份提示；队友不会出现按 Q 的误导。
func option_description(option: Dictionary) -> String:
	var description: String = str(option.get("desc", ""))
	var kind: String = str(option.get("kind", ""))
	# 构筑可读性（docs/119 §4.3 / §4.4，build_affinity）：招募卡写与已持有藏品的互动（入队即生效 / 培养后生效）；
	# 藏品卡写当前受益干员、触发条件、与已持有相近藏品的关系。换人卡的在 progression.open_swap 里。开关关时为空
	var extra := ""
	if kind == "recruit":
		# 10-23 用户「前面重复的介绍就不需要了」：卡头已写「招募 · 职业」，正文去掉开头的「X干员，」
		if _re_op == null:
			_re_op = RegEx.create_from_string("^[^，,]{1,3}干员[，,]\\s*")   # 只编译一次
		var re := _re_op
		description = re.sub(description, "")
	if kind == "recruit" and not option.get("swap", false):
		extra = ""   # 10-23 用户：招募卡正文不写联动，改为标签行「联动 N」+ 悬停提示（draw_panel_tip）
	elif kind == "relic":
		extra = g.progression.affinity.relic_lines(str(option.get("id", "")))
	if extra != "":
		description += "\n" + extra
	# 手动技能提示只属于干员卡：成长节点卡（prog）和带 op 的干员成长卡。公共成长卡（生存 / 机动 / 协同，doctor.passive_cards，
	# 没有 op）以前落到队长身上，队长有手动技能时（乌尔比安 S3）会把「按 Q 释放」拼进「协同·广」这类卡（用户 10-22 截图）
	if kind != "prog" and not (kind == "growth" and option.has("op")):
		return description
	var op = g.squad.get_op(str(option.get("op", g.ch.id)))
	if op == null:
		return description
	var stage: int = maxi(op.elite, int(option.get("elite", 0)))
	for i in 3:
		var sk: Dictionary = op.skill_def(i)
		if i > stage or sk.get("mode", "auto") != "manual" or op.g.ult != null:   # 终结技开着时手动技能按自动放（character.is_manual），不写「按 Q」
			continue
		var use: String = (("队长点技能键释放" if Pad.touch_ui() else "队长按 %s 释放" % PlayKeys.cur("ult")) if op.is_leader else "作为队友自动释放")
		var timing: String = "解锁后" if not op.skill_unlocked(i) else "技力满后"
		return "%s%s「%s」。\n%s" % [timing, use, sk.get("name", "技能"), description]
	return description


## 事件选项滚动：键盘 / 手柄焦点（g.nav_sel）换到屏外的卡时把它滚进来
var _ev_nav_seen := -1
func _ev_follow_focus() -> void:
	if g.choice_kind != "event" or not g.panel_scroll.visible or g.nav_sel == _ev_nav_seen:
		return
	if not (Pad.using or g.kb_nav) and _ev_nav_seen >= 0:
		return   # 鼠标 / 触屏在用：焦点不带着滚（只在打开时对一次起点）
	_ev_nav_seen = g.nav_sel
	if g.nav_sel >= 0 and g.nav_sel < g.panel_col.get_child_count():
		g.panel_scroll.ensure_control_visible(g.panel_col.get_child(g.nav_sel) as Control)


## 能滚的时候：滚动区上 / 下边缘渐隐 + 小箭头（还有内容在上面 / 下面）。画在面板最上层（draw_panel_tip）
func draw_ev_scroll_hint(ci: CanvasItem) -> void:
	if g.choice_kind != "event" or not g.panel_scroll.visible:
		return
	var bar = g.panel_scroll.get_v_scroll_bar()
	var room: float = float(bar.max_value) - float(bar.page)
	if room <= 1.0:
		return   # 放得下：和原来一样，不画
	var r := Rect2(g.panel_scroll.position, g.panel_scroll.size * g.panel_scroll.scale)   # 面板坐标（触屏滚动区整块缩放过）
	var sv: float = float(g.panel_scroll.scroll_vertical)
	var fade := 42.0
	var dark := Color(0.03, 0.04, 0.06, 0.85)
	var clear := Color(0.03, 0.04, 0.06, 0.0)
	var pulse: float = 0.6 + 0.4 * sin(UM.now() * 4.0) if not UM.rm() else 0.8
	var ax: float = minf(r.end.x, g.panel.size.x) - 12.0 if Loc.on() else r.get_center().x   # 外文的名字、说明常写满一行：箭头放到字右边的空处，不压在字上；界面放大时选项列右端伸出画面，箭头收在画面里（同 _ev_vis；docs/276 §16.7）
	if sv > 1.0:
		ci.draw_polygon(PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), Vector2(r.end.x, r.position.y + fade), Vector2(r.position.x, r.position.y + fade)]), PackedColorArray([dark, dark, clear, clear]))
		_chevron(ci, Vector2(ax, r.position.y + 10.0), -1.0, pulse)
	if sv < room - 1.0:
		ci.draw_polygon(PackedVector2Array([Vector2(r.position.x, r.end.y - fade), Vector2(r.end.x, r.end.y - fade), r.end, Vector2(r.position.x, r.end.y)]), PackedColorArray([clear, clear, dark, dark]))
		_chevron(ci, Vector2(ax, r.end.y - 10.0), 1.0, pulse)


## 小箭头（dir 1 = 朝下、-1 = 朝上），青色、随呼吸透明度
func _chevron(ci: CanvasItem, c: Vector2, dir: float, a: float) -> void:
	var col := Color(0.18, 0.72, 1.0, a)
	for k in 2:
		var y: float = c.y + dir * (k * 6.0 - 3.0)
		ci.draw_polyline(PackedVector2Array([Vector2(c.x - 9.0, y - dir * 4.0), Vector2(c.x, y + dir * 3.0), Vector2(c.x + 9.0, y - dir * 4.0)]), col, 2.0, true)


## 强制招募画面加「婉拒」（用户 11-05「加上」）：选项末尾多一项（数字键 / 方向键 / 手柄都能走到），画成招募卡下方次一级的小按钮
var decline_btn: Button
const DECLINE := "婉拒 · 改为一次成长三选一"
const DECLINE_ON := "确定婉拒 · 改为一次成长三选一"
## 对局离树时释放：「婉拒」按钮平时不挂在树上（只在强制招募时才加进面板），没人 free 就每开一局漏一个孤儿 Button（docs/335）
func release() -> void:
	if decline_btn != null and is_instance_valid(decline_btn) and decline_btn.get_parent() == null:
		decline_btn.free()
	decline_btn = null


## 电脑上 y 这一行碰到底部的指挥台了没有（界面 110% / 120% 时会）；只有外文改排法用它，中文恒为 false（docs/276 §16.7）
func _on_console(vs: Vector2, y: float, touch := false) -> bool:
	return Loc.on() and (touch or not lay().touch) and g.hud_view.v3.on() and y > g.hud_view.v3.rect(vs).position.y + 8.0


## 卡片下面那行操作提示压到指挥台的血量、头像时，挪到指挥台右边的空地折行画；返回画没画。中文界面放大时（squeezed）同
func _hint_aside(vs: Vector2, hints: Array, y: float) -> bool:
	if squeezed():
		if y + 4.0 <= vs.y - STAGE_BOT:
			return false
		y = maxf(y, g.hud_view.v3.rect(vs).position.y + 30.0)
	elif not _on_console(vs, y + 4.0):
		return false
	var x: float = g.hud_view.v3.rect(vs).end.x + 20.0
	var fr: Array = hints.map(func(s): return UI.rows_any(g.font, Loc.s(str(s)), 12, vs.x - 16.0 - x, 3))
	var h := 0.0
	for f in fr:
		h += f.lines.size() * float(f.lh)
	var py: float = minf(y, vs.y - 14.0 - (h - float(fr[0].lh)))
	for f in fr:
		UI.draw_rows(g.panel_fg, f.font, Vector2(x, py), f, UI.SUB)
		py += f.lines.size() * float(f.lh)
	return true


func add_recruit_decline() -> void:
	g.choices.append({"kind": "recruit_decline", "name": "婉拒", "desc": "改为一次成长三选一"})
	decline_btn.set_meta("i", g.choices.size() - 1)
	var touch: bool = bool(lay().touch)   # 手机：卡片更高，按钮贴到面板最底下那条空隙（卡底约 427 / 481）
	decline_btn.offset_top = -40.0 if touch else -86.0
	decline_btn.offset_bottom = -6.0 if touch else -48.0
	var half := 170.0
	if Loc.on():   # 外文长：左右对称放宽（docs/276 §16.7）
		for t in [DECLINE, DECLINE_ON]:
			half = maxf(half, UI.cwidth(g.font, Loc.s(t) + "   [9]", 15) * 0.5 + 18.0)
		half = minf(half, g.panel.size.x * 0.5 - 16.0) if g.panel.size.x > 0.0 else half
		if not touch and g.panel.size.y > 0.0:   # 界面 110% 时按键顶边比卡片底边还高：往下让到不碰卡片（docs/276 §16.7）
			var dy: float = clampf(CARDS_TOP + CARD_H * row_k + 8.0 - (g.panel.size.y - 86.0), 0.0, 42.0)
			decline_btn.offset_top += dy
			decline_btn.offset_bottom += dy
	var sq := squeezed()   # 界面放大：紧跟在卡片下面，和卡片一起缩（fit_row 留了位置）
	decline_btn.anchor_top = 0.0 if sq else 1.0
	decline_btn.anchor_bottom = 0.0 if sq else 1.0
	if sq:
		decline_btn.offset_top = floorf(page_y + page_k * (CARDS_TOP + CARD_H * row_k + UNDER_GAP))   # 按键画的时候位置会取整，往上取，不贴着等级牌
		decline_btn.offset_bottom = decline_btn.offset_top + UNDER_KEY
	decline_btn.pivot_offset = Vector2(half, 0.0)
	decline_btn.scale = Vector2(page_k, page_k)
	decline_btn.offset_left = -half
	decline_btn.offset_right = half
	if decline_btn.get_parent() == null:
		g.panel.add_child(decline_btn)
	g.panel.move_child(decline_btn, -1)
	decline_btn.visible = true
	decline_btn.queue_redraw()


func _draw_decline() -> void:
	var i: int = int(decline_btn.get_meta("i", -1))
	var hot: bool = (i == g.nav_sel) if (Pad.using or g.kb_nav) else decline_btn.is_hovered()
	var on: bool = confirm_on() and i == sel_i   # 已选中：青边 +「确定」，再点一次生效
	var r := Rect2(Vector2.ZERO, decline_btn.size)
	nudge_draw(decline_btn)
	if _on_console(g.panel.size, decline_btn.position.y + r.size.y):   # 垫实，指挥台的头像和字不从键里透出来
		decline_btn.draw_rect(r, Color(0.03, 0.035, 0.05, 0.9))
	decline_btn.draw_rect(r, Color(0.05, 0.06, 0.08, 0.72 if (hot or on) else 0.5))
	decline_btn.draw_rect(r, UI.CYAN if on else Color(0.55, 0.54, 0.52, 0.9 if hot else 0.45), false, 1.0)
	var key: String = "" if Pad.touch_ui() else ("Ⓐ" if Pad.using else str(i + 1))
	var txt: String = DECLINE_ON if on else DECLINE
	hot = hot or on
	UI.ctext(decline_btn, g.font, Vector2(0, r.size.y / 2.0 + 6.0), txt + ("   [%s]" % key if key != "" and not Pad.using else ""), 15, Color(0.86, 0.85, 0.82) if hot else Color(0.62, 0.61, 0.58), HORIZONTAL_ALIGNMENT_CENTER, r.size.x)


## 每帧：按面板种类推进入场动效（card_motion.update）；悬停抬起各种类共用
func animate_cards(dt: float) -> void:
	if not g.panel.visible:
		if ev_cg != null:
			release_event_cg()   # 面板关了：放掉事件插画
		return
	g.panel_fg.queue_redraw()
	g.panel_tip.queue_redraw()
	if decline_btn.visible:
		decline_btn.queue_redraw()
	motion.update(dt)
	_ev_follow_focus()


## 卡片图标：按种类取对应贴图（relic_ / growth_ / weapon_ / evo_ / skill_），没有则返回 null
func card_icon(o: Dictionary) -> Texture2D:
	if o.has("icon"):
		return g.tex.get(o.icon)
	match o.kind:
		"relic":
			return g.tex.get("relic_" + o.id)
		"growth", "filler":   # 补给卡图标与成长卡同前缀（growth_oil / growth_atk；急救补给停用、没有图，退回画首字）
			return g.tex.get("growth_" + o.id)
		"weapon":
			return g.tex.get("weapon_" + o.id)
		"prog":
			return g.tex.get(o.get("icon", ""), null) if o.get("icon", "") != "" else null
		"recruit":
			var pt: Texture2D = g.tex.get("ally_" + o.id)
			return pt
	return null


func card_color(o: Dictionary) -> Color:
	if o.has("col"):
		return o.col
	match o.kind:
		"relic":
			return UI.CAT_COL.get(g.RL[o.id].lane_name, UI.GOLD)
		"recruit":
			return Color(0.55, 0.9, 0.55)
		"prog":
			if o.get("col", null) != null:
				return o.col
			return Color(0.8, 0.55, 1.0) if o.get("elite", 0) > 0 else Color(0.55, 0.85, 1.0)
		"branch_pick":
			return Color(0.55, 0.85, 1.0)   # 培养路线卡：同干员深度卡
		"weapon":
			return D.WEAPONS[o.id].col
	return UI.CYAN


func draw_card(card: Button, o: Dictionary, i: int) -> void:
	nudge_draw(card)
	if motion.begin(card, i):
		return   # 升级选卡翻面前：这一帧画的是卡背
	var hov := card_on(card, i)   # 强高亮 = 已选中（确定步骤关掉时 = 悬停 / 焦点）
	var r := Rect2(Vector2(0, card.get_meta("oy", 0.0)), card.size)
	if hov:
		for k in 3:
			card.draw_rect(r.grow(2.0 + k * 3.0), Color(UI.CYAN.r, UI.CYAN.g, UI.CYAN.b, 0.12 - k * 0.035), false, 3.0)
	var top := Color(0.118, 0.129, 0.153, 0.95)
	var bot := Color(0.059, 0.067, 0.082, 0.95)
	card.draw_polygon(PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]), PackedColorArray([top, top, bot, bot]))
	card.draw_rect(Rect2(r.position, Vector2(r.size.x, 1)), Color(1, 1, 1, 0.14))
	card.draw_rect(r, UI.CYAN if hov else Color(1, 1, 1, 0.11), false, 1.0)
	if card_hover_only(card, i):
		card.draw_rect(r.grow(1.0), Color(UI.CYAN.r, UI.CYAN.g, UI.CYAN.b, 0.6), false, 1.0)   # 悬停 / 焦点未选中：只一道细青边
	var tag := card_tag(o)
	var tsz := 12
	var iy: float = ((84.0 if card.get_meta("phone", false) else 100.0) if card.get_meta("compact", false) else 124.0) - float(card.get_meta("name_up", 0.0))   # 图标中心离卡顶多远
	var under: bool = Loc.on() and card.get_meta("phone", false)   # 外文手机：标签长，光环先画，刻度线不压标签的字
	if under:
		UI.halo(card, r.position + Vector2(r.size.x / 2.0, iy), 40.0 if card.get_meta("compact", false) else 58.0, UI.CYAN, hov)
	var troom := 0.0
	if Loc.on():
		var chip_x: float = r.size.x - detail_chip_w() - 10.0 if card.get_meta("more", false) and card.get_meta("phone", false) else r.size.x - (14.0 if Pad.touch_ui() else 44.0)
		troom = chip_x - 14.0 - 6.0
		var tf := _fit_tag(tag, troom, r.size.x / 2.0 - (54.0 if card.get_meta("compact", false) else 72.0))
		tag[0] = tf[0]
		tag[1] = tf[1]
		tsz = tf[2]
		if tf[3] != "":
			UI.strip(card, UI.slim(g.font, UI.fs(10)), r.position + Vector2(14, 24 + UI.fs(12)), "", tf[3], Color.WHITE, UI.TEXT, 10)
	if Loc.on() and tag[1] == "" and UI.strip_width(g.font, tag[0], "", tsz) > troom:   # 只有英文小标、又放不下：小标自己收字距、缩字（docs/276 §16.7）
		UI.strip_en(card, g.font, r.position + Vector2(14, 14), tag[0], UI.CYAN if hov else Color(1, 1, 1, 0.88), tsz, troom)
	else:
		UI.strip(card, g.font, r.position + Vector2(14, 14), tag[0], tag[1], UI.CYAN if hov else Color(1, 1, 1, 0.88), UI.TEXT, tsz)
	if card.get_meta("more", false) and card.get_meta("phone", false):
		draw_detail_chip(card, r, i)
	elif not Pad.touch_ui():   # 右上序号 = 数字键，触屏不画（10-31 TA H7）
		UI.ctext(card, g.font, r.position + Vector2(r.size.x - 40, 32), str(i + 1), 17, UI.TEXT if hov else Color(0.43, 0.47, 0.51), HORIZONTAL_ALIGNMENT_RIGHT, 24)
	if tag[2] != "":
		var rw := UI.cwidth(g.font, tag[2], 10) + 10.0
		card.draw_rect(Rect2(r.position + Vector2(14, 40), Vector2(rw, 15)), tag[3])
		UI.ctext(card, g.font, r.position + Vector2(19, 52), tag[2], 10, Color(0.08, 0.06, 0.02))
	# 图标 + 光环
	var compact: bool = card.get_meta("compact", false)
	var ph: bool = card.get_meta("phone", false)   # 手机：图标 / 名字上移，说明区更高、字更大
	# 电脑：说明末行和标签行之间至少留半行（12-04 协调人审招募卡：拉普兰德三行简介末行贴着标签行）；
	# 放不下就把图标 / 名字 / 说明整体上移，不缩字号；同一排取最大值一起移（10-23 用户：并排小人同高）
	var up := 0.0
	if not ph and card.get_parent() != null:
		for sib in card.get_parent().get_children():
			if sib is Button:
				up = maxf(up, _desc_up(sib, r.size.y))
	var c := r.position + Vector2(r.size.x / 2.0, iy - up)
	if not under:
		UI.halo(card, c, 40.0 if compact else 58.0, UI.CYAN, hov)
	var name: String = o.name
	var glyph := name.substr(0, 1)
	if o.kind == "relic":
		glyph = g.RL[o.id].name.substr(0, 1)
	elif o.kind == "weapon":
		glyph = D.WEAPONS[o.id].glyph
	if Loc.on():   # 没有图标时画的首字：英文取译名首字母、日文取译名首字
		glyph = Loc.s(g.RL[o.id].name if o.kind == "relic" else name).substr(0, 1) if o.kind != "weapon" else glyph
	var ic: Texture2D = card_icon(o)
	var bob := sin(g.t * 2.0 + i) * 2.0
	# 干员相关的卡（招募 / 成长 / 精英化 / 技能进阶）没有专属图标时，画该干员的待机第一帧
	var opid: String = o.id if o.kind == "recruit" else o.get("op", "")
	var idle: Dictionary = op_idle(opid) if ic == null and opid != "" else {}
	if not idle.is_empty():
		# 统一规则（10-23 用户：三张卡里乌尔比安很小、斯卡蒂很大）：@2x 精细版，所有人同一倍率（1 屏幕像素 = 1 个 @2x 像素，
		# 不按画布 / 取景窗缩放），脚底对齐到同一条线；身高差只来自人物本身（同一 Spine 尺度，约 70–80 像素）
		var hi: float = A.hires_of(idle.tex)
		var ks: float = 2.0 / hi   # 1 美术像素 = 2 屏幕像素（@2x 帧 1:1，1 倍帧 ×2）
		var bb: Rect2 = idle.bb
		var ft = idle.foot
		var foot2 := Vector2(float(ft[0]), float(ft[1])) * hi if ft is Array and ft.size() >= 2 else Vector2(idle.fw / 2.0, UI.foot_row(idle.fh, hi))
		var feet := c + Vector2(0, (40.0 if compact else 44.0) + bob)
		if o.kind == "recruit":
			motion.draw_deploy(card, i, feet.round())
		if motion.icon_a > 0.0:
			var sc = motion.icon_scale * ks
			var dst := Rect2(feet - (foot2 - bb.position) * sc + motion.icon_off, bb.size * sc)
			dst.position = dst.position.round()
			card.draw_texture_rect_region(idle.tex, dst, bb)
	elif o.kind == "swap_keep" or o.kind == "branch_back" or o.kind == "offer_decline":
		UI.icon(card, "exit", c + Vector2(0, bob), 40.0 if compact else 56.0, Color(0.8, 0.83, 0.86))   # 不替换 / 返回上一步
	elif ic != null:
		draw_icon_fit(card, ic, c + Vector2(0, bob), 64.0 if compact else 96.0)
	else:
		UI.text(card, g.font, c + Vector2(-40, 13 + bob), glyph, 34, card_color(o), HORIZONTAL_ALIGNMENT_CENTER, 80, 3)
	var nm := name
	if o.kind == "relic":
		nm = g.RL[o.id].name
	nm = Loc.s(nm)   # 英文：先翻再量（译名比中文长得多）
	var ta: float = motion.text_a   # 招募：落地后名字 / 说明 / 标签再淡入
	var roomy: bool = card.get_meta("roomy", false)   # 手机横屏缩小后的卡：加大内边距（PAD_X_PHONE 等）
	var px: float = PAD_X_PHONE if roomy else 20.0
	var ny: float = NAME_Y_PHONE if roomy else ((160.0 if ph else 184.0) if compact else 230.0) - up
	var nx: float = px if roomy else 0.0
	# 名字按卡宽缩字（11-01 巡检二轮：手机「水月 · 惊跳反射·余悸」被宽度裁成「水月 · 惊跳反射 ·」，后两字直接没了）
	var nsz: int = (24 if card.has_meta("brief") else 22) if ph else 20
	var nmax: float = r.size.x - 2.0 * maxf(nx, 10.0) - 8.0
	var nfont: Font = UI.name_font(g.font)   # 按画名字用的字体量（g.font 量出来偏窄，英文长名被裁掉尾巴）
	var nf: Dictionary = _name_two(nm, nsz, nmax) if Loc.on() else {}
	var n0 := nsz
	while nsz > (ceili(n0 * 0.8) if Loc.on() else (15 if ph else 14)) and nfont.get_string_size(nm, HORIZONTAL_ALIGNMENT_LEFT, -1, UI.fs(nsz)).x > nmax:   # UI.text 画时还会按 fs 放大，这里按放大后的量
		nsz -= 1
	var long: bool = nfont.get_string_size(nm, HORIZONTAL_ALIGNMENT_LEFT, -1, UI.fs(nsz)).x > nmax
	if not nf.is_empty():   # 外文名缩到八成还放不下：折两行（末行在原基线、首行往上），不写「…」（docs/276 §16.7）
		UI.draw_rows(card, nf.get("font", nfont), r.position + Vector2(nx, ny - (nf.lines.size() - 1) * float(nf.lh)), nf, Color(UI.TEXT.r, UI.TEXT.g, UI.TEXT.b, ta), HORIZONTAL_ALIGNMENT_CENTER, r.size.x - 2.0 * nx, 3)
	else:
		if long:
			nm = UI.fit_line(nfont, nm, nsz, nmax, nsz)[0]
		UI.text(card, UI.name_font(g.font), r.position + Vector2(nx, ny), nm, nsz, Color(UI.TEXT.r, UI.TEXT.g, UI.TEXT.b, ta), HORIZONTAL_ALIGNMENT_CENTER, r.size.x - 2.0 * nx, 3)
	var fd: Dictionary = card.get_meta("fit", {})
	if not fd.is_empty():
		var dy: float = DESC_Y_PHONE if roomy else ((176.0 if ph else 198.0) if compact else 244.0) - up
		var dc := Color(0.86, 0.9, 0.93, ta) if card.has_meta("brief") and card.get_meta("phone", false) else Color(0.655, 0.69, 0.725, ta)   # 电脑：各类卡说明同字号同色（用户 10-30）；phone = 建卡时的 lay().touch
		if UI.phone_ink and not card.has_meta("brief"):
			dc = Color(UI.PHONE_SUB, ta)
		UI.draw_fit(card, fd.get("font", g.font), r.position + Vector2(px, dy), fd, dc, HORIZONTAL_ALIGNMENT_CENTER, r.size.x - 2.0 * px)
	# 作用对象：这张卡影响编队里的哪些干员（招募卡列这名干员的伤害特征）；说明区最多到 306，标签行在 310
	var chips: Array = card.get_meta("affects", [])
	if not chips.is_empty():
		var cup: float = CHIP_UP_PHONE if roomy else 53.0
		var cfs: int = CHIP_FS_PHONE if (ph and card.has_meta("brief")) else 11
		if roomy and Loc.on():   # 外文：一个片折成两行时往下挪进它和操作条之间的空地，不碰说明末行（docs/276 §16.7）
			cup -= clampf(UI.chip_rows_h(g.font, chips, r.size.x - 2.0 * px, 1, cfs) - 30.0, 0.0, 8.0)
		UI.chip_row(card, g.font, r.position + Vector2(r.size.x / 2.0, r.size.y - cup), chips, r.size.x - (2.0 * px if roomy else 32.0), 1, "流派" if o.kind in ["recruit", "swap_out"] else "影响", cfs, ta)
	# 底部操作条：普通钢蓝；悬停青底深字
	var ab := Rect2(r.position + Vector2(20, r.size.y - 46), Vector2(r.size.x - 40, 30)) if roomy else Rect2(r.position + Vector2(16, r.size.y - 44), Vector2(r.size.x - 32, 30))
	if ph and card.has_meta("brief"):
		ab = Rect2(r.position + Vector2(16, r.size.y - 54), Vector2(r.size.x - 32, 42))   # 手机：选择条 42 高（× 0.9 ≈ 38 界面像素）
	card.draw_rect(ab, UI.CYAN if hov else Color(UI.STEEL.r, UI.STEEL.g, UI.STEEL.b, 0.4))
	var ink := Color(0.04, 0.07, 0.09) if hov else Color.WHITE
	var sfs := 17 if ph else 14   # 10-31 TA H7：操作条只写「选择」，序号只在右上角（桌面）
	var act := "确定" if hov and confirm_on() else "选择"   # 选中后操作条就是「确定」键：再点这张卡生效
	var w1 := g.font.get_string_size(UI.Loc.s(act), HORIZONTAL_ALIGNMENT_LEFT, -1, UI.fs(sfs)).x
	var sx := ab.get_center().x - w1 / 2.0
	if ph and card.has_meta("brief"):
		sfs = BTN_FS_PHONE
		sx = ab.get_center().x - g.font.get_string_size(UI.Loc.s(act), HORIZONTAL_ALIGNMENT_LEFT, -1, UI.fs(sfs)).x / 2.0
	UI.text(card, g.font, Vector2(sx, ab.position.y + (ab.size.y / 2.0 + 6.0 if (ph and card.has_meta("brief")) else (21.0 if ph else 20.0))), act, sfs, ink)
	motion.end(card, i, o)


## 电脑卡说明末行要离标签行半行：不够时需要整体上移多少（最多 DESC_UP_MAX）；没有说明 / 标签、手机卡为 0
func _desc_up(card: Button, h: float) -> float:
	var fd: Dictionary = card.get_meta("fit", {})
	if card.get_meta("phone", false) or card.get_meta("roomy", false) or fd.is_empty() or card.get_meta("affects", []).is_empty():
		return 0.0
	var dy0: float = 198.0 if card.get_meta("compact", false) else 244.0
	var bottom: float = dy0 + mini(fd.lines.size(), int(fd.get("n", fd.lines.size()))) * float(fd.lh)
	var chip_top: float = h - 53.0 - (UI.fs(11) + 8.0)
	return clampf(bottom + float(fd.lh) * 0.5 - chip_top, 0.0, DESC_UP_MAX)


## 卡片左上角标签：[英文, 中文, 稀有度小牌, 小牌底色]
func card_tag(o: Dictionary) -> Array:
	if o.kind == "relic" and not o.has("cat"):
		var rd: Dictionary = g.RL[o.id]
		var rar: String = rd.rarity
		var chip: Array = {"稀有": ["RARE", Color(0.62, 0.72, 0.85)], "核心": ["CORE", UI.GOLD], "升华": ["ASCEND", Color(0.72, 0.64, 1.0)], "遭诅古物": ["CURSED", UI.RED]}.get(rar, ["", Color.WHITE])
		if Loc.en():   # 英文：左上英文标签 + 稀有度小牌已说全，中文那段（译出来又是 Control · Rare）不再并排，免得压到「详情」
			return [UI.CAT_EN.get(rd.lane_name, "RELIC"), "", chip[0], chip[1]]
		return [UI.CAT_EN.get(rd.lane_name, "RELIC"), "%s · %s" % [rd.lane_name, rar], chip[0], chip[1]]
	var cat := "成长  GROWTH"
	if o.has("cat"):
		cat = o.cat
	elif o.kind == "recruit":
		cat = "招募 · " + o.get("cls", "") + "  RECRUIT"
	elif o.kind == "prog":
		cat = ("精英化  ELITE" if o.get("elite", 0) > 0 else "成长节点  NODE")   # 11-07 用户「干员培养…明明是成长节点」：同图鉴「成长」页、docs/76 叫法
	elif o.kind == "weapon":
		cat = "支援  " + D.WEAPONS[o.id].en
	# 「中文  ENGLISH」拆成两段；没有英文的整段当中文
	var parts := cat.split("  ", false)
	if parts.size() >= 2 and parts[parts.size() - 1].to_upper() == parts[parts.size() - 1]:
		var cn_s := "  ".join(parts.slice(0, parts.size() - 1))
		if Loc.en() and not cn_s.contains("·"):   # 英文：单个类别词（成长节点 / 协同 / 机动）译出来和英文标签重复
			cn_s = ""
		return [parts[parts.size() - 1], cn_s, "", Color.WHITE]
	return ["", cat, "", Color.WHITE]


## 按整数倍把像素图标放大到不超过 target 像素，居中画在 c
func draw_icon_fit(ci: CanvasItem, tx: Texture2D, c: Vector2, target: float, mod := Color.WHITE) -> void:
	var w := float(tx.get_width())
	var h := float(tx.get_height())
	var k: float = maxf(1.0, floorf(target / maxf(w, h)))
	if maxf(w, h) > target:
		k = target / maxf(w, h)
	var sz := Vector2(w, h) * k
	ci.draw_texture_rect(tx, Rect2((c - sz / 2.0).round(), sz), false, mod)


## 外文事件选项条露在屏幕里的宽度（电脑）：界面大小 110 / 120% 时选项列（中线 + 12 起、宽 596）右端伸出屏幕，
## 确定键、序号、提示都收到这以内（docs/276 §16.7）；中文和触屏恒为整条宽
func _ev_vis(w: float) -> float:
	return w if lay().touch or not Loc.on() else minf(w, g.panel.size.x / 2.0 - 12.0)


## 外文选项条的名字 + 小牌（docs/276 §16.7）：都让开右上角的「确定」键。名字不小于 18 号、和全部小牌排得进一行就一行；
## 不然小牌另起一行，名字 22 → 17 号，还放不下折两行。返回 {fs, names, nw, tags, two, y1（首行基线）, cy（小牌顶）, dy（说明顶）, extra（条多高多少）}
func _ev_lay(o: Dictionary, w: float) -> Dictionary:
	var nm := UI.Loc.s(str(o.name))
	var tx0 := 112.0
	var room: float = w - tx0 - 14.0 - 10.0
	if confirm_on():
		room -= g.font.get_string_size(UI.Loc.s("确定"), HORIZONTAL_ALIGNMENT_LEFT, -1, UI.fs(14)).x + 16.0
	var chips: Array = o.get("chips", [])
	var tags: Array = chips.map(func(c): return UI.Loc.s(str(c[0])))
	var wid := func(a: Array) -> float:
		var q := 0.0
		for s in a:
			q += g.font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x + 18.0
		return q
	var tw: float = wid.call(tags)
	var nw: float = maxf(1.0, serif.get_string_size(nm, HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x)
	var fs := clampi(int(22.0 * (room - tw - 8.0) / nw), 18, 22) if tw > 0.0 else clampi(int(22.0 * room / nw), 17, 22)
	if serif.get_string_size(nm, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x + (tw + 8.0 if tw > 0.0 else 0.0) <= room:
		return {"fs": fs, "names": [nm], "nw": serif.get_string_size(nm, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x, "tags": tags, "two": false, "y1": 38.0, "cy": 20.0, "dy": 50.0, "extra": 0.0}
	var row_w: float = w - tx0 - (10.0 if Pad.touch_ui() else 56.0)   # 右边留给序号
	if tw > row_w:
		tags = chips.map(func(c): return UI.Loc.short(str(c[0])))
	fs = clampi(int(22.0 * room / nw), 17, 22)
	var names := [nm]
	if serif.get_string_size(nm, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > room:
		fs = 18
		names = Array(UI.wrap_px(serif, nm, fs, room))
	var y1 := 33.0 if names.size() == 1 else 29.0
	var last: float = y1 + (names.size() - 1) * (fs + 3.0)
	var two := not chips.is_empty()
	var dy: float = last + 30.0 if two else last + 12.0
	return {"fs": fs, "names": names, "nw": 0.0, "tags": tags, "two": two, "y1": y1, "cy": last + 7.0, "dy": dy, "extra": maxf(0.0, dy - 50.0)}


## 外文事件页（电脑）：说明行数多，整列只超出滚动区一点点时，收掉各条里多出来的空白，不用滚就能看全（docs/276 §16.7）。
## 收完还放不下的照旧滚动（和中文一样）
func _ev_squeeze(cards: Array) -> void:
	var over: float = ev_bars_h - 14.0 - (g.panel.size.y - EV_HINT_ROOM - float(lay().ev_col_top))
	if over <= 0.0:
		return
	var slack: Array = cards.map(func(c): return maxf(0.0, c.custom_minimum_size.y - maxf(84.0, float(c.get_meta("evl").dy) + float(c.get_meta("fit").h) + 12.0)))
	var room: float = slack.reduce(func(a, b): return a + b, 0.0)
	if room < over:
		return
	ev_bars_h = 0.0
	for i in cards.size():
		cards[i].custom_minimum_size.y = floorf(cards[i].custom_minimum_size.y - slack[i] * over / room)
		ev_bars_h += cards[i].custom_minimum_size.y + 14.0


## 外文的选项条底板：撕边多边形偶尔自交、引擎拆不开，那一条就没有底，长说明直接压在底栏上（「郁金香的委托」第 4 条，中文也没有底，
## 见 docs/276 §16.7）。换成后面一条画得出来的形状。每帧都问，拆多边形不便宜：按事件、第几条、条的大小记住
var _bar_cache := {}
func _ev_bar_shape(art: Dictionary, i: int, size: Vector2) -> PackedVector2Array:
	var key := "%s|%d|%s" % [art.key, i, size]
	if not _bar_cache.has(key):
		if _bar_cache.size() >= 32:
			_bar_cache.clear()
		var sc := Transform2D(Vector2(size.x / 596.0, 0.0), Vector2(0.0, size.y / 100.0), Vector2.ZERO)
		var out: PackedVector2Array = art.bars[i % art.bars.size()]
		for k in art.bars.size():
			var s: PackedVector2Array = art.bars[(i + k) % art.bars.size()]
			if UI.can_fill(sc * s):
				out = s
				break
		_bar_cache[key] = out
	return _bar_cache[key]


## 选项条的名字行（名字 + 效果小牌）：外文长，一行排不下就先缩名字（22 → 最小 16），还排不下再把小牌换成短名；中文原样。
## 返回 [名字字号, 各小牌的字]
func _ev_row(nm: String, chips: Array, room: float) -> Array:
	var tags: Array = chips.map(func(c): return UI.Loc.s(str(c[0])))
	if not UI.Loc.on():
		return [22, tags]
	var nw: float = maxf(1.0, serif.get_string_size(nm, HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x)
	var fs := 22
	for t in [tags, chips.map(func(c): return UI.Loc.short(str(c[0])))]:
		tags = t
		var tw := 0.0 if tags.is_empty() else 8.0
		for s in tags:
			tw += g.font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x + 18.0
		fs = clampi(int(22.0 * (room - tw) / nw), 16, 22)
		if nw * fs / 22.0 + tw <= room:
			break
	return [fs, tags]


## 事件选项条（C 版式）：左端撕边的暗条 + 墨圈里的图标 + 衬线标题 + 效果小牌 + 说明（Label）+ 右侧序号；
## 选中：浅色底 + 左侧蓝色竖条 + 蓝色序号
func draw_event_bar(card: Button, o: Dictionary, i: int) -> void:
	var sk = ev_skin()
	if sk != null:
		sk.draw_bar(self, card, o, i)
		return
	nudge_draw(card)
	var hov: bool = card_on(card, i) and not o.get("disabled", false)   # 强高亮 = 已选中（确定步骤关掉时 = 悬停 / 焦点）
	var hint_hov: bool = card_hover_only(card, i) and not o.get("disabled", false)
	card.self_modulate.a = 0.45 if o.get("disabled", false) else 1.0   # 买不起的选项（深蓝之心的房间）整条压暗
	var art := event_art(g.panel_title_text)
	var ox: float = card.get_meta("ox", 0.0)
	var w := card.size.x
	var base := Vector2(ox, 0)
	var ph: bool = card.get_meta("phone", false)   # 手机：条本体 74 高，图标 48、标题 30、说明 40 起
	var tx0: float = 100.0 if ph else 112.0
	var shape: PackedVector2Array = _ev_bar_shape(art, i, card.size) if UI.Loc.on() else art.bars[i % art.bars.size()]
	var sp := PackedVector2Array()
	for q in shape:
		sp.append(base + Vector2(q.x * w / 596.0, q.y * card.size.y / 100.0))
	if (hov or hint_hov) and _on_console(g.panel.size, card.get_global_rect().end.y):   # 选中的条是半透明的：落在指挥台上时先垫一层，说明不和头像混在一起
		UI.fill_poly(card, sp, Color(0.07, 0.07, 0.075, 0.9))
	UI.fill_poly(card, sp, Color(0.925, 0.91, 0.882, 0.14) if hov else (Color(0.925, 0.91, 0.882, 0.07) if hint_hov else Color(0.07, 0.07, 0.075, 0.9)))
	var en_ring: PackedVector2Array = art.ensos[i % art.ensos.size()]
	var er := PackedVector2Array()
	for q in en_ring:
		er.append(base + q + Vector2(-6.0 if ph else 0.0, card.size.y / 2.0 - 50.0))
	UI.fill_poly(card, er, Color(0.925, 0.91, 0.882, 0.55 if hov else 0.22))
	var ink := Color(0.925, 0.91, 0.882)
	var icn: String = o.get("icon", "")
	var itx: Texture2D = g.tex.get(icn) if icn != "" and icn != "exit" else null
	if itx != null:
		draw_icon_fit(card, itx, base + Vector2(50.0 if ph else 56.0, card.size.y / 2.0), 48.0 if ph else 64.0)
	else:
		UI.icon(card, "exit", base + Vector2(50.0 if ph else 56.0, card.size.y / 2.0), 28.0 if ph else 32.0, ink)
	var nm := UI.Loc.s(str(o.name))
	var chips: Array = o.get("chips", [])
	var evl: Dictionary = card.get_meta("evl", {})
	var row := _ev_row(nm, chips, w - 10.0 - tx0) if evl.is_empty() else [evl.fs, evl.tags]
	if evl.is_empty():
		card.draw_string(serif, base + Vector2(tx0, 30.0 if ph else 38.0), nm, HORIZONTAL_ALIGNMENT_LEFT, -1, row[0], Color.WHITE if hov else ink)
	else:
		for li in evl.names.size():
			card.draw_string(serif, base + Vector2(tx0, evl.y1 + li * (evl.fs + 3.0)), evl.names[li], HORIZONTAL_ALIGNMENT_LEFT, -1, evl.fs, Color.WHITE if hov else ink)
	var x := tx0 + serif.get_string_size(nm, HORIZONTAL_ALIGNMENT_LEFT, -1, row[0]).x + 14.0   # 按译名量（日文 / 英文更长，标签别压名字）
	if not evl.is_empty() and evl.two:
		x = tx0
	for k in chips.size():
		var chp: Array = chips[k]
		var cw := g.font.get_string_size(row[1][k], HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x + 12.0
		var cr := Rect2(base + Vector2(x, (12.0 if ph else 20.0) if evl.is_empty() else float(evl.cy)), Vector2(cw, 18))
		card.draw_rect(cr, Color(chp[1].r, chp[1].g, chp[1].b, 0.9), false, 1.0)
		card.draw_string(g.font, cr.position + Vector2(6, 13), row[1][k], HORIZONTAL_ALIGNMENT_LEFT, -1, 11, chp[1])
		x += cw + 6.0
	var fb: Dictionary = card.get_meta("fit", {})
	if not fb.is_empty():
		UI.draw_fit(card, g.font, base + Vector2(tx0, (40.0 if ph else 50.0) if evl.is_empty() else float(evl.dy)), fb, Color(0.81, 0.79, 0.76))
	if hov and confirm_on():
		# 已选中：右上角画「确定」小键、序号不画（再点这一条生效）；触屏同样画
		var cw2: float = g.font.get_string_size(UI.Loc.s("确定"), HORIZONTAL_ALIGNMENT_LEFT, -1, UI.fs(14)).x + 16.0
		var cb := Rect2(base + Vector2(_ev_vis(w) - 14.0 - cw2, 10.0), Vector2(cw2, 26))   # 右上角（名字行右端），不压说明
		card.draw_rect(cb, Color(0.18, 0.72, 1.0))
		UI.text(card, g.font, cb.position + Vector2(0, 18), "确定", 14, Color(0.04, 0.07, 0.09), HORIZONTAL_ALIGNMENT_CENTER, cb.size.x)
	elif not Pad.touch_ui():   # 序号 = 数字键，触屏不画（10-31 TA H7）
		var nw := 40.0 if (Loc.on() or ev_squeezed()) and i > 8 else 24.0   # 两位数宽 29，24 的格子只画得出第一位（中文界面 100% 时还是，docs/276 §16.7）
		var nx: float = w - 34.0
		if _ev_vis(w) < w:
			nx = minf(nx, _ev_vis(w) - 6.0 - UI.cwidth(g.font, str(i + 1), 24) / 2.0)
		UI.ctext(card, g.font, base + Vector2(nx - nw / 2.0, card.size.y / 2.0 + 10.0), str(i + 1), 24, Color(0.18, 0.72, 1.0) if (hov or hint_hov) else Color(0.37, 0.36, 0.35), HORIZONTAL_ALIGNMENT_CENTER, nw)
	if hov:
		card.draw_rect(Rect2(base + Vector2(8, 20), Vector2(8, card.size.y - 40.0)), Color(0.18, 0.72, 1.0, 0.25))
		card.draw_rect(Rect2(base + Vector2(10, 22), Vector2(4, card.size.y - 44.0)), Color(0.18, 0.72, 1.0))


## 翻节点卡（docs/154）：卡面与演出在 screens/node_cards_ui.gd（卡背纹样、结局色边、发牌 → 起手 → 翻转 → 揭示 → 退场）；
## 这里只把卡片数据整理成绘制参数
func draw_node_card(card: Button, o: Dictionary, i: int) -> void:
	var c: Dictionary = o.get("node", {})
	var ends: Array = (c.get("ends", []) as Array).filter(func(e): return Cfg.endings_cleared.has(e))
	var hot: bool = (card_hot(card, i) or card_on(card, i)) and g.endg.flipped < 0
	var st := {
		"i": i, "n": g.choices.size(), "low": squeezed(), "nudge": nudge(), "hot": hot, "sel": confirm_on() and i == sel_i and g.endg.flipped < 0, "flipped": g.endg.flipped,
		"deal_t": motion.t0, "flip_t": g.endg.flip_t, "ends": ends, "ends_cols": ends.map(func(e): return g.endg.ending_col(e)),
		"center_x": (card.get_global_transform().affine_inverse() * g.panel_box.get_global_rect().get_center()).x,
		"hover_k": _ease_meta(card, "hover_k", 1.0 if hot else 0.0, 0.14),
		"relic_tex": {},
	}
	for e in ends:   # 各主题的信物都从结局数据取（原来写死水月三件，萨米卡底只有名字没有图标）
		var rr := NodeCardsUI.route_relic(e)
		st.relic_tex[rr] = g.tex.get("relic_" + rr)
	if g.endg.flipped == i:
		var t: String = str(c.get("type", ""))
		match t:
			"incident":
				var ev: Dictionary = g.endg.ev_by_id.get(str(c.get("event", "")), {})
				st.face_title = str(ev.get("name", "不期而遇"))
				st.face_body = str(ev.get("text", ""))
				if c.get("must", false) and not ends.is_empty():   # 只写已达成过的结局（未知路线不泄露）
					st.face_tag = " / ".join(ends.map(func(e): return NodeCardsUI.route_name(e)))
			"wish":
				st.face_title = "消失的习俗"
				st.face_body = "亮出三件藏品，选一件带走；也可以付生命多拿一件。"
			"rest":
				st.face_title = "安全屋"
				st.face_body = "休整、添加燃料，或重整编制。"
			"shop":
				st.face_title = "诡意行商"
				st.face_body = "行商就地摆开货摊，进一次商店。"
			"elite":
				var ln: Dictionary = c.get("line", {})   # 结局线的那张：路线自己的名字和说明
				st.face_title = str(ln.get("name", "紧急作战"))
				st.face_body = str(ln.get("text", "一支精英小队从边缘压上来。全部击败，得宝箱与源石锭。"))
				if not ends.is_empty():
					st.face_tag = " / ".join(ends.map(func(e): return NodeCardsUI.route_name(e)))
	card.self_modulate.a = 1.0
	NodeCardsUI.draw_card(card, card.size, c, st, g.font, serif)


## 卡片上的平滑量（悬停抬起、卡外文字淡入淡出）：按界面时钟朝 target 线性逼近，dur 秒走完 0→1；减少动态 / 无头时直接到位
func _ease_meta(node: Object, key: String, target: float, dur: float) -> float:
	var now := UM.now()
	var v: float = float(node.get_meta(key, target))
	var last: float = float(node.get_meta(key + "_t", now))
	if UM.rm() or UM.skip_all():
		v = target
	else:
		v = move_toward(v, target, (now - last) / maxf(0.01, dur))
	node.set_meta(key, v)
	node.set_meta(key + "_t", now)
	return v


## 干员待机条的第一帧：{tex, fw, fh}（按 data/characters/<id>.json 的 sprites.idle；没有返回空）
func op_idle(cid: String) -> Dictionary:
	if _idle_cache.has(cid):
		return _idle_cache[cid]
	var out := _op_idle(cid)
	_idle_cache[cid] = out
	return out


## 选卡 / 属性面板 / 作战记录每帧每张卡都调 op_idle：以前每次都读盘解析干员 JSON（load_def）+ 扫目录，10-25 帧率审计改成按干员缓存（纯画面数据）
var _idle_cache := {}

func _op_idle(cid: String) -> Dictionary:
	if cid == "" or not Character.list_ids().has(cid):
		return {}
	var cdef: Dictionary = Character.def_of(cid)
	var sp = cdef.get("sprites", {}).get("idle", null)
	if sp == null:
		return {}
	var tn: String = sp if sp is String else sp.get("tex", "")
	var tx: Texture2D = A.tex_hi(tn)   # 界面位用 @2x 精细版（10-23 用户「选人和图鉴放精细版」；局内 g.tex 是 1 倍，不共用）
	if tx == null:
		return {}
	var frames: int = int(sp.get("frames", 0)) if sp is Dictionary else 0
	if frames <= 0:
		frames = maxi(1, tx.get_width() / tx.get_height())
	if Character.strip_mirror(cdef, "idle"):
		tx = A.mirror_strip(tx, frames)   # 待机条画反了（docs/84）：用镜像副本
	var fw0: int = tx.get_width() / frames
	var ft = (sp.get("foot") if sp is Dictionary else null)
	if ft == null:
		ft = cdef.get("sprites", {}).get("foot", null)
	var cdx := float(A.tex_hi(tn).get_meta(&"_crop_dx", 0))   # 取镜像前的原贴图（mirror_strip 副本不带 meta）
	if ft is Array and ft.size() >= 2 and cdx > 0.0:   # 网页超限立绘裁了每帧左边（art.web_crop_strip，水月 / 浊心斯卡蒂）：脚底横坐标同步左移，不然人偏、被框切
		ft = [float(ft[0]) - cdx / A.hires_of(tx), ft[1]]
	var out := {"tex": tx, "fw": fw0, "fh": tx.get_height(), "win": UI.op_win(fw0, tx.get_height(), A.hires_of(tx), ft), "foot": ft, "frames": frames}
	if not _bb_cache.has(tn):
		_bb_cache[tn] = UI.idle_bb(tx, frames)
	out["bb"] = _bb_cache[tn]
	return out


## 干员贴图集（运行中招募 / 测试编入时补加载）
func load_op_tex(cid: String) -> void:
	g.load_op_fx(cid)   # 手机网页开局没读的专属特效帧条（docs/287 §3 ①）
	Sfx.warm_op(cid)   # 手机网页开局只注册了编队的专属音效（sfx.warm_begin，docs/319 §15）
	load("res://scripts/characters/blocks/ob_core.gd").seg_warm([cid])   # 干员积木段按编队读（docs/415）：选卡这一刻在界面上编译，不落在战斗帧
	g.load_op_sprites(cid)   # 与开局同一份槽表（含受击 / 倒下 / 无盾条）


## 选卡 / 商店 / 事件：焦点卡片的说明被截断（或作用对象标签收成了「+N」）时，在面板最上层画完整说明（卡片下方，放不下放上方）
func draw_panel_tip() -> void:
	_detail_box = Rect2()
	draw_ev_scroll_hint(g.panel_tip)
	var box: BoxContainer = g.panel_col if (g.choice_kind == "event" and g.state == Game.S.CHOICE) else g.panel_box
	var vs := g.panel_tip.size
	for card in box.get_children():
		if not (card is Button) or card.is_queued_for_deletion():
			continue
		var fd: Dictionary = card.get_meta("fit", {})
		var cut: bool = card.get_meta("chips_cut", false)
		var links: String = card.get_meta("links", "")
		if card.has_meta("brief") and card.get_meta("phone", false):
			# 手机 / 平板：只有点开「详情」的那张画完整说明（含联动 / 被收起的影响对象）
			if card.get_index() != detail_i or not card.get_meta("more", false):
				continue
		elif card.has_meta("brief"):
			# 电脑：干员卡只写了一句，悬停时给完整说明
			if not (card.get_meta("more", false) or cut or links != "") or not g.panel_ui.card_hot(card, card.get_index()):
				continue
		elif ((fd.is_empty() or fd.get("fit", true)) and not cut and links == "" and not card.has_meta("squad_cut")) or not g.panel_ui.card_hot(card, card.get_index()):
			continue
		var gr: Rect2 = card.get_global_rect()
		var it: Dictionary = card.get_meta("item", {})
		var title: String = it.get("name", "") if not it.is_empty() else (g.choices[card.get_index()].get("name", "") if card.get_index() < g.choices.size() else "")
		var fallback: String = it.get("desc", "") if not it.is_empty() else (g.choices[card.get_index()].get("desc", "") if card.get_index() < g.choices.size() else "")
		var desc: String = tip_text(card.get_meta("full_desc", fallback), card.get_meta("affects", []) if cut else [], links if card.has_meta("brief") else "")
		if card.has_meta("brief") and card.get_meta("phone", false):
			_draw_phone_detail(card, title, desc)
			return
		if card.has_meta("brief"):
			g.hud_view.draw_tooltip(vs, Rect2(gr.position - g.panel_tip.get_global_rect().position, gr.size), title, "完整说明", desc, "", UI.CYAN, g.panel_tip)
			return
		var sub := "完整说明"
		if links != "" and not card.has_meta("brief"):
			desc = links   # 10-23 用户：招募卡提示框只列生效的藏品 / 联动，不重复干员介绍
			sub = "联动与连携" if links.contains("连携：") and (links.contains("联动：") or links.contains("入队即生效：")) else ("连携" if links.contains("连携：") else "联动")
		g.hud_view.draw_tooltip(vs, Rect2(gr.position - g.panel_tip.get_global_rect().position, gr.size), title, sub, desc, "", UI.CYAN, g.panel_tip)
		return


## 完整说明的正文：说明 + 收成「+N」的作用对象（chips，没收起时给空数组）+ 联动 / 连携明细，各占一行，画的时候逐行译
static func tip_text(desc: String, chips: Array, links: String) -> String:
	# 「联动 N」「与 X 连携」的明细在 links 里单独成行，「影响」只列作用对象
	var aff: Array = chips.map(func(c): return str(c[0])).filter(func(t): return not (t.begins_with("联动 ") or t.ends_with("连携")))
	if not aff.is_empty():
		desc += "\n影响：" + Loc.list(aff)
	return desc + ("\n" + links if links != "" else "")


## 手机「详情」：完整说明直接盖在这张卡上（卡头标签和「详情」键、底部选择条露在外面，点「详情」收起、点选择条照常选），
## 不另外弹框挡住别的卡。正文 18 号起、最小 15（× 0.9 缩放），放不下才截断
func _draw_phone_detail(card: Button, title: String, desc: String) -> void:
	var tip: Control = g.panel_tip
	var sc: float = g.panel_box.scale.x
	var gr: Rect2 = card.get_global_rect()
	var o: Vector2 = gr.position - tip.get_global_rect().position + Vector2(0, card.get_meta("oy", 0.0) * sc)
	var r := Rect2(o + Vector2(6.0, 42.0) * sc, Vector2(card.size.x - 12.0, card.size.y - 42.0 - 60.0) * sc)
	var pad := 14.0 * sc
	var sizes := [17, 16, 15, 14]
	var tr := {}
	var th := 0.0   # 标题比一行多占的高
	if Loc.on():   # 外文：标题折到三行写全，正文跟着往下让；商人货架的卡窄，一行放不下几个词，框左右对称放宽，加到最高还写不完就再宽一档（不出面板）
		var whole := false
		for bw in [240.0, 300.0, 360.0, 430.0, 500.0]:
			if r.size.x < bw:
				r.position.x = clampf(r.get_center().x - bw / 2.0, 6.0, maxf(6.0, tip.size.x - bw - 6.0))
				r.size.x = bw
			tr = UI.fit_rows(g.font, title, 19, r.size.x - 2.0 * pad, 3, 14)
			th = (tr.lines.size() - 1) * float(tr.lh)
			if UI.fit(g.font, desc, r.size.x - 2.0 * pad, tip.size.y - 12.0 - 48.0 * sc - pad - th, sizes, 3.0).fit:
				whole = true
				break
		if not whole:
			sizes += [13, 12]
	var fd := UI.fit(g.font, desc, r.size.x - 2.0 * pad, r.size.y - 48.0 * sc - pad - th, sizes, 3.0)
	if not fd.fit:
		# 详情就是完整说明，不截断（10-28 用户截图「已持有…」）：最小字号仍放不下就把框加高，先向下盖住操作条，再整体上移，以面板为界
		if Loc.on():   # 外文：量高和排版用同一档字号，不然最后一行会被截
			sizes = [sizes[-1]]
		var need: float = UI.fit(g.font, desc, r.size.x - 2.0 * pad, 1e6, [sizes[-1]], 3.0).h + 48.0 * sc + pad + th
		r.size.y = minf(need, tip.size.y - 12.0)
		r.position.y = clampf(r.position.y, 6.0, maxf(6.0, tip.size.y - 6.0 - r.size.y))
		fd = UI.fit(g.font, desc, r.size.x - 2.0 * pad, r.size.y - 48.0 * sc - pad - th, sizes, 3.0)
	if Loc.on():
		_detail_box = r
	tip.draw_rect(r, Color(0.035, 0.045, 0.06, 0.97))
	tip.draw_rect(r, Color(UI.CYAN, 0.7), false, 1.0)
	tip.draw_rect(Rect2(r.position, Vector2(3.0, r.size.y)), UI.CYAN)
	if not tr.is_empty():
		UI.draw_rows(tip, g.font, r.position + Vector2(pad, 28.0 * sc), tr, Color.WHITE)
	else:
		UI.text_fit(tip, g.font, r.position + Vector2(pad, 28.0 * sc), title, 19, Color.WHITE, r.size.x - 2.0 * pad, 14)
	UI.draw_fit(tip, g.font, r.position + Vector2(pad, 46.0 * sc + th), fd, Color(0.86, 0.92, 0.95))


## 英文版卡面一句话（docs/276 §10，同 brief 的规则）：第一行、去括号、截到第一个「; 」「. 」；太长时在「: 」「, 」处取带数字的前半句
const BRIEF_MAX_EN := 64
static var _re_paren_en: RegEx


static func _has_cjk(t: String) -> bool:   # 看传进来的原文，不先译：brief() 靠它判断「还没译」（docs/276 §16.7，以前先译再看，英 / 韩文手机卡上整句没缩短）
	for ch in t:
		var c := ch.unicode_at(0)
		if c >= 0x4e00 and c <= 0x9fff:
			return true
	return false


static func _brief_en(desc: String) -> String:
	if _re_paren_en == null:
		_re_paren_en = RegEx.create_from_string("\\s*\\([^)]*\\)")
	var raw: String = desc.strip_edges().split("\n")[0]
	var sent: String = _re_paren_en.sub(raw, "", true)
	for sep in ["; ", ". "]:
		var k := sent.find(sep)
		if k > 0:
			sent = sent.substr(0, k)
	sent = sent.strip_edges().trim_suffix(".")
	if sent.length() <= BRIEF_MAX_EN:
		return sent
	var has_num := RegEx.create_from_string("[0-9]").search(sent) != null
	for sep in [": ", ", "]:
		var k := sent.find(sep)
		while k >= 16:
			var head := sent.substr(0, k).strip_edges()
			if head.length() > BRIEF_MAX_EN + 16:
				break
			if not has_num or RegEx.create_from_string("[0-9]").search(head) != null:
				return head
			k = sent.find(sep, k + 1)
	return sent
