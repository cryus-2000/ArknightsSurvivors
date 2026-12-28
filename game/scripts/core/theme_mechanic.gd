extends RefCounted
## 主题机制接口（docs/357 §6.2、docs/364）：灯火、溟痕、灯标、黑潮缩圈这类「主题玩法」各写一个子类，放在主题包里
## （res://themes/<id>/mech/），主题清单 theme.json 的 mechanics 段按顺序列出要用哪些；ThemePack.make_mechanics 实例化，
## 挂在 game.mechs（数组，清单顺序）/ game.mech(id)。核心循环只在固定的挂钩点按清单顺序逐个调用，不认具体机制。
##
## 挂钩点（调用位置与改造前写死的调用逐帧同一处，同种子玩法不变——tools/theme_parity.py）：
##   on_player_tick(dt)      game._update_player：队长回复之后、护盾之前（灯火熄灭掉血、黑潮缩圈）
##   on_player_hit(dmg, src) combat.enemy_hit：控制 / 凋亡结算之后、侵蚀之前（受击掉灯火）
##   on_status_tick(dt)      enemies.update_status：侵蚀之后（溟痕：减速 / 掉血 / 神经损伤）；返回 true = 已经结算了
##                           巢涌光环与神经损伤，核心不再做缺省结算
##   on_spawn_tick()         spawner._horde_tail_rest：补给箱之后、商人之前（自然溟痕刷新）
##   on_world_tick(dt)       game 杂项段：结局箱之后、骑士之前（引航灯标）
##   on_arena_freeze(fresh)  run/arena.gd 最终 Boss 场地冻结末尾（缩圈重置阶段、溟痕清掉场地里的）
##   draw_floor(w)           render/world 地砖之后、地面薄纱 / 压暗之前（换整片地面：萨米结局四时光之沙；纯画面）
##   floor_cover() -> float  draw_floor 换的地面盖住了多少：0 = 没换（缺省），0–1 = 正在换，1 = 整片换完。大于 0 时场外的景（萨米的暴风雪、雪原氛围）
##                           改由这个机制的 draw_storm 画，正在换的那几秒里旧景怎么退场也归它
##   draw_storm(w, top)      场外的景：top = false 在地面压暗之后、单位之下；true 在单位之上（代替主题自己的场外画法 + 飘雪）；只画
##   draw_ground(w)          render/world 溟痕层之后（萨米国度 / Boss 地面件的占位画法；w = world 渲染器，画到 w.g.wcv）
##   draw_air(w)             render/world 单位排序层之后、己方放置物 / 子弹 / 敌弹之前（萨米国度空中雾 + 受影响标记：罩在单位身上；敌弹 / 预警在 foe_top 照样在上）
##   status_items() -> Array HUD 状态标签片（hud_bars.status_items 末尾追加）：[[文字, 颜色, 进度 0..1 或 -1], …]，缺省空
##   draw_front(w)           render/world 敌方顶层、敌弹之后（萨米敌人攻击特效 mech_fx，docs/401）；只画
## 机器人挂钩（docs/364 §6；批跑的机器人按主题机制走位，不认具体机制）：
##   bot_return_dir(p, margin) -> Vector2  手残机器人：要不要先往回走（ZERO = 不用）
##   bot_score(q, s) -> float              高手：候选落点打分，传入当前分、返回改后的分（照原来的加减顺序做，浮点结果不变）
##   bot_goal(bot, p) -> Vector2           高手：目标方向（INF = 没意见；可写 bot.beacon_hold / beacon_w）
##   bot_outside_dir(p) -> Vector2         高手 / master 冲刺：在边界外时指回去的方向（ZERO = 在界内）
##   bot_land_bad(land, p) -> bool         高手 / master 冲刺：落点不可取
##   bot_pull(pull) -> Vector2             普通机器人：改拉力（缺省原样返回）
##   bot_steer(at, mv) -> Vector2          普通机器人：拉力合成后改移动向量（at = autotest 实例，存计时状态）
## 子类自己声明 `var g: Game` 与 `_init(game)`（带类型的 g 让 := 推断照常生效）；没实现的挂钩是空操作。
## 约束：挂钩里抽随机数的次数、顺序必须和搬家前完全一样；纯画面的东西照旧走 g.vrng。

var id := ""


func on_player_tick(_dt: float) -> void:
	pass


func on_player_hit(_dmg: float, _src: Dictionary) -> void:
	pass


func on_status_tick(_dt: float) -> bool:
	return false


func on_spawn_tick() -> void:
	pass


func on_world_tick(_dt: float) -> void:
	pass


## 最终 Boss 场地冻结那一刻（run/arena.gd freeze 末尾；fresh = 冻结前圈还没开始）
func on_arena_freeze(_fresh: bool) -> void:
	pass


func draw_floor(_w) -> void:
	pass


func floor_cover() -> float:
	return 0.0


func draw_storm(_w, _top: bool) -> void:
	pass


func draw_ground(_w) -> void:
	pass


func draw_front(_w) -> void:
	pass


const _NO_SORT := []


func draw_air(_w) -> void:
	pass


func status_items() -> Array:
	return _NO_SORT


func bot_return_dir(_p: Vector2, _margin: float) -> Vector2:
	return Vector2.ZERO


func bot_score(_q: Vector2, s: float) -> float:
	return s


func bot_goal(_bot, _p: Vector2) -> Vector2:
	return Vector2.INF


func bot_outside_dir(_p: Vector2) -> Vector2:
	return Vector2.ZERO


func bot_land_bad(_land: Vector2, _p: Vector2) -> bool:
	return false


func bot_pull(pull: Vector2) -> Vector2:
	return pull


func bot_steer(_at, mv: Vector2) -> Vector2:
	return mv


## ---- 主题自有面板 / 输入 / 路口（11-25 萨米密文板，docs/411）：没实现的主题全是空操作 ----
## on_deck(deck)          endings._show_deck 发牌前：改卡（萨米布局「下一个路口」）
## on_key(k) -> bool      game._unhandled_input 对局中（PLAY）未绑定的按键：返回 true = 已处理
## touch_btn() -> String  触屏终结技键左上角的主题按钮文字（"" = 不画）；on_touch_btn() 点了它
## choice_pick(i)         progression.pick 在 choice_kind == "mech" 且选项 mech == 本机制 id 时转来
## choice_bot() -> int    自动模式 / 测试选 "mech" 面板的哪一项
## report() -> Dictionary 批跑遥测（非空才进 BALANCE 行的 mech_<id>）
func on_deck(_deck: Array) -> void:
	pass


func on_key(_k: int) -> bool:
	return false


func touch_btn() -> String:
	return ""


## 桌面底栏（hud_v3）冲刺行左边的空位；p = 这一行的底线左端。没实现的主题不画
func hud_key_row(_hv, _p: Vector2, _s: float) -> void:
	pass


## hud_key_row 会画东西的机制返回 true：底栏左翼就每帧画，不走签名缓存（hud_v3._left_sig）
func hud_key_live() -> bool:
	return false


func on_touch_btn() -> void:
	pass


func choice_pick(_i: int) -> void:
	pass


func choice_bot() -> int:
	return 0


func report() -> Dictionary:
	return {}


## on_relic_lost(rid)     endings._lose_relic：藏品交出去了（按持有件数缓存规则的机制要重建）
func on_relic_lost(_rid: String) -> void:
	pass


## event_op(d)            事件选项里的 {"mech": d}（endings._apply_op，docs/414）：各机制认自己的键，其余忽略
func event_op(_d: Dictionary) -> void:
	pass
