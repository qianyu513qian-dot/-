class_name LootInspectView
extends Control
## 检验台：战利品实物摆在木台中央，左边铜烛台、右边一台天平，放大镜搁在右上角。
## 秤、烛、镜都是台面上的物件——点击它们或把货拖到火上/秤盘上即完成操作；
## 观察到的现象由 main 记录——判断完全靠玩家对照《全鉴》。
## 工具完成后发出 inspected(kind)："weight" / "work" / "smell"。

signal inspected(kind: String)

var tier := "common"
var loot_name := ""
var loot_kind := "chunk"
var weight_value := 6  ## 斤（上秤后显示）

var revealed := { "weight": false, "work": false, "smell": false }

var item_pos := Vector2.ZERO  ## 物品中心（拖动会变）
var item_held := false
var grab_offset := Vector2.ZERO
var burnt := false  ## 已灼烧过
var blisters := false  ## 假货漆泡（烧后可见）
var charred := false  ## 草木类烧焦边

var lens_on := false
var lens_pos := Vector2(-100, -100)
var has_lens_pos := false
var work_found := false  ## 放大镜照到物品即认出做工
var hotspot := Vector2(160, 120)  ## 微观破绽位置（放大镜扫到即揭示做工线索）

var weighed := false
var scale_anim := 0.0
var flame_on := false  ## 蜡烛点燃中（点燃=持续灼烧放在火上的货）
var flame_progress := 0.0
var flash_kind := ""  ## 刚揭示的线索类型（检验台画一圈金色闪边提示）
var flash_t := 0.0
var burned := false
var item_on_flame := false  ## 货被放到火上灼烧
var _flip_wobble := 0.0  ## 放回原位时的回弹

var _t := 0.0
var _sway_seed := 0.0

## 素材贴图：textures/ 下放同名 PNG 即自动启用（无图回退程序绘制）
const TEX_FILES := {
	"loot": {
		"tusk": "res://textures/loot_tusk.png", "herb": "res://textures/loot_herb.png",
		"crystal": "res://textures/loot_crystal.png", "letter": "res://textures/loot_letter.png",
		"horn": "res://textures/loot_horn.png", "chunk": "res://textures/loot_chunk.png",
	},
	"scale": "res://textures/tool_scale.png",
	"candle": "res://textures/tool_candle.png",
	"lens": "res://textures/tool_lens.png",
	"wood": "res://textures/wood_counter.png",
}
static var _tex_cache := {}


static func tex_of(key: String) -> Texture2D:
	var path: String = ""
	if TEX_FILES["loot"].has(key):
		path = TEX_FILES["loot"][key]
	elif TEX_FILES.has(key):
		path = TEX_FILES[key]
	if path == "":
		return null
	if not _tex_cache.has(path):
		_tex_cache[path] = load(path) if ResourceLoader.exists(path) else null
	return _tex_cache[path]
var _sway_seed := 0.0
var _sfx: AudioStreamPlayer


static func kind_for_name(loot_name: String) -> String:
	if loot_name.contains("牙") or loot_name.contains("尾巴"):
		return "tusk"
	if loot_name.contains("草") or loot_name.contains("药") or loot_name.contains("野果") or loot_name.contains("花"):
		return "herb"
	if loot_name.contains("矿") or loot_name.contains("石") or loot_name.contains("晶") or loot_name.contains("蜂蜜"):
		return "crystal"
	if loot_name.contains("信") or loot_name.contains("书"):
		return "letter"
	if loot_name.contains("角"):
		return "horn"
	return "chunk"

# 检验台布局（按控件尺寸比例计算）
var home_pos := Vector2.ZERO
var scale_zone := Rect2()
var flame_zone := Rect2()
var lens_home := Vector2.ZERO
var item_rect := Rect2()

const KIND_BASE_WEIGHT := {
	"tusk": 3.0, "herb": 0.6, "crystal": 11.0, "letter": 0.5, "horn": 16.0, "chunk": 7.0,
}
const TIER_MULT := { "fake": 0.30, "inferior": 0.65, "common": 1.0, "fine": 1.35 }


func _ready() -> void:
	custom_minimum_size = Vector2(340, 280)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_sfx = AudioStreamPlayer.new()
	add_child(_sfx)
	_layout()


func _play(n: String) -> void:
	if _sfx != null:
		_sfx.stream = SFX.get_stream(n)
		_sfx.play()


func _layout() -> void:
	home_pos = Vector2(size.x * 0.5, size.y * 0.40)
	scale_zone = Rect2(Vector2(size.x * 0.60, size.y * 0.52), Vector2(size.x * 0.36, size.y * 0.42))
	flame_zone = Rect2(Vector2(size.x * 0.04, size.y * 0.52), Vector2(size.x * 0.26, size.y * 0.42))
	lens_home = Vector2(size.x * 0.52, size.y * 0.72)
	item_rect = Rect2(home_pos - Vector2(56, 62), Vector2(112, 124))


func setup(p_tier: String, p_name: String) -> void:
	tier = p_tier
	loot_name = p_name
	loot_kind = LootInspectView.kind_for_name(p_name)
	weight_value = int(round(KIND_BASE_WEIGHT.get(loot_kind, 7.0) * TIER_MULT[tier]))
	revealed = { "weight": false, "work": false, "smell": false }
	weighed = false
	scale_anim = 0.0
	flame_on = false
	flame_progress = 0.0
	flash_kind = ""
	flash_t = 0.0
	burned = false
	blisters = false
	charred = false
	lens_on = false
	has_lens_pos = false
	item_held = false
	item_on_flame = false
	item_pos = home_pos
	queue_redraw()


func tier_mult() -> float:
	match tier:
		"fake":
			return 0.30
		"inferior":
			return 0.65
		"fine":
			return 1.35
	return 1.0


func _process(delta: float) -> void:
	_t += delta
	if flash_t > 0.0:
		flash_t = maxf(0.0, flash_t - delta)
	# 只有蜡烛点燃且货在火上才推进灼烧；移走/熄灭即重置进度（防止点一下火就揭穿）
	if not (flame_on and item_on_flame):
		flame_progress = 0.0
	if flame_on and item_on_flame and flame_progress < 1.0:
		flame_progress = minf(1.0, flame_progress + delta / 1.2)
		if flame_progress >= 1.0:
			burned = true
			item_on_flame = false
			item_pos = home_pos
			_flip_wobble = 0.35
			if tier == "fake":
				blisters = true
			if loot_kind == "herb":
				charred = true
			if not revealed["smell"]:
				revealed["smell"] = true
				inspected.emit("smell")
		queue_redraw()
	if _flip_wobble > 0.0:
		_flip_wobble = maxf(0.0, _flip_wobble - delta)
	if lens_on or item_held:
		queue_redraw()


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		if item_held:
			item_pos = event.position - grab_offset
		if lens_on:
			lens_pos = event.position
			# 热区跟随货的当前位置（拖走也能照），半径 66
			if item_pos.distance_to(lens_pos) < 66.0 and not revealed["work"]:
				revealed["work"] = true
				work_found = true
				inspected.emit("work")
				_play("click")
		queue_redraw()
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			# 点秤盘 → 上秤
			if scale_zone.has_point(event.position) and not weighed:
				weigh()
				return
			# 点蜡烛 → 点燃 / 熄灭
			if flame_zone.has_point(event.position):
				flame_on = not flame_on
				if not flame_on:
					item_on_flame = false  # 熄灭即撤火：灼烧进度重置
				_play("flame")
				queue_redraw()
				return
			# 点放大镜 → 拿起
			if lens_home.distance_to(event.position) < 40.0 and not lens_on:
				lens_on = true
				has_lens_pos = true
				lens_pos = event.position
				_play("click")
				queue_redraw()
				return
			# 抓货
			var grab := Rect2(item_pos - Vector2(58, 66), Vector2(116, 132))
			if grab.has_point(event.position):
				item_held = true
				grab_offset = item_pos - event.position
		else:
			if lens_on:
				lens_on = false  # 放下放大镜：留在松手位置（has_lens_pos 保持，画在台面上）
			if item_held:
				item_held = false
				if item_on_flame and not flame_zone.has_point(item_pos):
					item_on_flame = false  # 从火上拿开：进度重置
				# 松手落区：秤盘 → 上秤；点燃的火焰 → 放上灼烧；点燃前放火上 → 提示无效但货留在原地
				if scale_zone.has_point(item_pos) and not weighed:
					weigh()
				elif flame_zone.has_point(item_pos):
					if flame_on:
						item_on_flame = true
						item_pos = flame_zone.get_center() + Vector2(0, -18)
					else:
						log_hint()
					queue_redraw()


var hint_t := 0.0
var hint_text := ""

func log_hint() -> void:
	hint_text = "蜡烛没点——先点烛台，再把货放上去灼烧。"
	hint_t = 2.2


## 工具揭示线索时的视觉反馈：金色闪边 + 检验进度点
func flash_clue(kind: String) -> void:
	flash_kind = kind
	flash_t = 0.9
	queue_redraw()


func _draw() -> void:
	_layout()
	_draw_wood()
	_draw_scale_stand()
	_draw_flame_stand()
	_draw_loot()
	_draw_lens_idle()
	# 检验进度：三枚圆点（已揭示=金色实心）
	for i in 3:
		var dot := Vector2(size.x * 0.5 - 21 + i * 21, 14)
		var filled: bool = revealed.get(["work", "weight", "smell"][i], false)
		if filled:
			draw_circle(dot, 6.0, Color("#e0b354"))
		else:
			draw_arc(dot, 6.0, 0, TAU, 16, Color("#8a7a5f"), 2.0)
	# 提示条（点燃前放火上等）
	if hint_t > 0.0:
		hint_t = maxf(0.0, hint_t - 0.016)
		draw_rect(Rect2(Vector2(4, size.y - 30), Vector2(size.x - 8, 24)), Color(0.10, 0.06, 0.03, 0.85))
		draw_string(UITheme.ui_font(), Vector2(12, size.y - 13), hint_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color("#e0b354"))
	# 刚揭示的线索：金色闪边
	if flash_t > 0.0:
		var a := clampf(flash_t / 0.9, 0.0, 1.0)
		draw_rect(Rect2(Vector2(2, 2), size - Vector2(4, 4)), Color(0.88, 0.70, 0.33, 0.65 * a), false, 3.0)
		var kind_cn: String = str({"work": "做工", "weight": "分量", "smell": "气味"}.get(flash_kind, ""))
		if kind_cn != "":
			draw_string(UITheme.ui_font(), Vector2(size.x * 0.5 - 30, size.y - 12), "✓ %s已查验" % kind_cn, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(0.88, 0.70, 0.33, a))
	if lens_on and has_lens_pos:
		_draw_lens(lens_pos)


## 暖木台面：底色 + 横板缝 + 板纹 + 右上暖光 + 暗角
func _draw_wood() -> void:
	var wood_tex: Texture2D = tex_of("wood")
	if wood_tex != null:
		draw_texture_rect(wood_tex, Rect2(Vector2.ZERO, size), true)
	else:
		draw_rect(Rect2(Vector2.ZERO, size), Color("#4a3826"))
	# 横板
	for i in 4:
		var y := size.y * (0.22 + 0.2 * i)
		draw_line(Vector2(0, y), Vector2(size.x, y), Color("#3a2c1e"), 2.0)
		draw_line(Vector2(0, y + 2), Vector2(size.x, y + 2), Color("#5a4232"), 1.0)
	# 板纹（短弧线暗示年轮与划痕）
	for i in 10:
		var x := size.x * (0.08 + 0.09 * i)
		var y2 := size.y * (0.2 + 0.55 * sin(i * 2.3))
		draw_arc(Vector2(x, y2), 14.0 + 4.0 * (i % 3), 0.4, 2.4, 12, Color(0, 0, 0, 0.10), 1.5)
	# 右上暖光（灯笼方向）
	for i in 5:
		draw_rect(Rect2(Vector2(size.x * (0.55 - i * 0.1), 0), Vector2(size.x * (0.45 + i * 0.1), size.y * 0.6)), Color(0.91, 0.63, 0.23, 0.05))
	# 暗角
	draw_rect(Rect2(Vector2.ZERO, Vector2(size.x, size.y * 0.10)), Color(0, 0, 0, 0.18))
	draw_rect(Rect2(Vector2(0, size.y * 0.92), Vector2(size.x, size.y * 0.08)), Color(0, 0, 0, 0.22))


## 天平：立柱 + 横梁（scale_anim 驱动倾斜）+ 双盘 + 称重读数牌
func _draw_scale_stand() -> void:
	var scale_tex: Texture2D = tex_of("scale")
	if scale_tex != null:
		var tex_size := scale_tex.get_size()
		var fit := minf(scale_zone.size.x / tex_size.x, scale_zone.size.y / tex_size.y) * 0.9
		var dsize := tex_size * fit
		var dpos := scale_zone.get_center() - dsize / 2 + Vector2(0, 6)
		draw_texture_rect(scale_tex, Rect2(dpos, dsize), false)
		# 读数牌仍由程序叠加（保证可读）
		if weighed and scale_anim >= 0.99:
			var txt2 := "%d 斤" % weight_value
			var f2 := UITheme.ui_font()
			var w2 := f2.get_string_size(txt2, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x
			draw_rect(Rect2(scale_zone.get_center() + Vector2(-w2 / 2 - 8, -118), Vector2(w2 + 16, 22)), Color(0.10, 0.06, 0.03, 0.85))
			draw_string(f2, scale_zone.get_center() + Vector2(-w2 / 2, -102), txt2, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color("#e0b354"))
		return
	var base := Vector2(scale_zone.get_center().x, scale_zone.end.y - 14)
	var top := base + Vector2(0, -74)
	# 底座与立柱
	draw_rect(Rect2(base + Vector2(-34, -6), Vector2(68, 12)), Color("#3a2c1e"))
	draw_rect(Rect2(base + Vector2(-28, -4), Vector2(56, 8)), Color("#5a4232"))
	draw_line(base + Vector2(0, -4), top, Color("#6d4a2c"), 6.0)
	draw_circle(top, 5.0, Color("#c9a046"))
	# 横梁：称重时摆动（scale_anim 0→1 由摆到平）
	var ang := -0.12 + 0.12 * clampf(scale_anim, 0.0, 1.0)
	ang += sin(_t * 6.0) * 0.02 * (1.0 - clampf(scale_anim, 0.0, 1.0))
	var half := 52.0
	var left_end := top + Vector2(-cos(ang) * half, sin(ang) * half)
	var right_end := top + Vector2(cos(ang) * half, -sin(ang) * half)
	draw_line(left_end, right_end, Color("#8a6a3a"), 5.0)
	draw_circle(left_end, 4.0, Color("#c9a046"))
	draw_circle(right_end, 4.0, Color("#c9a046"))
	# 双盘（吊线 + 浅盘）
	for e in [[left_end, -1], [right_end, 1]]:
		var ep: Vector2 = e[0]
		draw_line(ep, ep + Vector2(0, 16), Color("#8a7a5f"), 2.0)
		draw_arc(ep + Vector2(0, 18), 16.0, 0, PI, 20, Color("#c9a046"), 4.0)
	# 称重读数牌（秤上直接出数）
	if weighed and scale_anim >= 0.99:
		var txt := "%d 斤" % weight_value
		var f := UITheme.ui_font()
		var w := f.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x
		draw_rect(Rect2(scale_zone.get_center() + Vector2(-w / 2 - 8, -118), Vector2(w + 16, 22)), Color(0.10, 0.06, 0.03, 0.85))
		draw_string(f, scale_zone.get_center() + Vector2(-w / 2, -102), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color("#e0b354"))


## 铜烛台：盘 + 蜡柱 + 焰（点燃=多层暖焰 + 光晕照亮左侧台面）
func _draw_flame_stand() -> void:
	var candle_tex: Texture2D = tex_of("candle")
	var base := flame_zone.get_center() + Vector2(0, 26)
	if candle_tex != null:
		var csize := candle_tex.get_size()
		var cfit := minf(flame_zone.size.x / csize.x, flame_zone.size.y / csize.y) * 0.85
		var cd := csize * cfit
		draw_texture_rect(candle_tex, Rect2(base - cd / 2, cd), false)
		# 火焰与光晕永远程序画（动画）
		if flame_on:
			for i in 4:
				draw_circle(base + Vector2(0, -cd.y * 0.42), 30.0 + i * 14.0 + sin(_t * 7.0 + i) * 3.0, Color(0.91, 0.63, 0.23, 0.07))
			var fh1 := 22.0 + 5.0 * sin(_t * 9.0)
			var fpts := PackedVector2Array([
				base + Vector2(-10, -cd.y * 0.42), base + Vector2(-5, -cd.y * 0.42 - fh1 * 0.5),
				base + Vector2(0, -cd.y * 0.42 - fh1), base + Vector2(5, -cd.y * 0.42 - fh1 * 0.5), base + Vector2(10, -cd.y * 0.42),
			])
			draw_colored_polygon(fpts, Color(0.91, 0.63, 0.23, 0.9))
		if item_on_flame:
			var keep2 := item_pos
			item_pos = base + Vector2(0, -cd.y * 0.42 - (30.0 if flame_on else 14.0))
			_draw_loot()
			item_pos = keep2
		draw_string(UITheme.ui_font(), base + Vector2(-16, 24), "烛台", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color("#c7b291"))
		return
	var base := base2  # 无贴图回退：旧程序绘制
	# 铜盘
	draw_arc(base, 22.0, 0, PI, 20, Color("#c9a046"), 5.0)
	draw_line(base + Vector2(-22, 0), base + Vector2(22, 0), Color("#c9a046"), 2.0)
	# 蜡柱
	draw_rect(Rect2(base + Vector2(-7, -26), Vector2(14, 26)), Color("#e8dcc4"))
	draw_rect(Rect2(base + Vector2(-7, -26), Vector2(4, 26)), Color("#f2e8d0"))
	if flame_on:
		# 光晕（照亮周围台面）
		for i in 4:
			draw_circle(base + Vector2(0, -40), 34.0 + i * 16.0 + sin(_t * 7.0 + i) * 3.0, Color(0.91, 0.63, 0.23, 0.07))
		# 多层焰
		var h1 := 20.0 + 5.0 * sin(_t * 9.0)
		var h2 := 13.0 + 4.0 * sin(_t * 11.0 + 1.0)
		var pts1 := PackedVector2Array([
			base + Vector2(-10, -26), base + Vector2(-5, -26 - h1 * 0.5),
			base + Vector2(0, -26 - h1), base + Vector2(5, -26 - h1 * 0.5), base + Vector2(10, -26),
		])
		draw_colored_polygon(pts1, Color(0.91, 0.63, 0.23, 0.9))
		var pts2 := PackedVector2Array([
			base + Vector2(-5, -26), base + Vector2(-2, -26 - h2 * 0.5),
			base + Vector2(0, -26 - h2 * 1.25), base + Vector2(2, -26 - h2 * 0.5), base + Vector2(5, -26),
		])
		draw_colored_polygon(pts2, Color("#f2e8d0"))
		# 灼烧中的货贴在火焰上方
		if item_on_flame:
			var keep := item_pos
			item_pos = base + Vector2(0, -26 - h1 - 14)
			_draw_loot()
			item_pos = keep
	else:
		# 熄灭的烛芯 + 一缕烟
		draw_line(base + Vector2(0, -26), base + Vector2(0, -30), Color("#2b1c10"), 2.0)
		draw_arc(base + Vector2(2, -38), 6.0, -PI / 2, PI / 3, 10, Color(0.5, 0.5, 0.5, 0.25), 1.5)
	# 台签
	draw_string(UITheme.ui_font(), base + Vector2(-16, 24), "烛台", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color("#c7b291"))


func _draw_loot() -> void:
	var bob := sin(_t * 2.2) * 0.8
	var sway := sin(_t * 7.0) * (0.10 if item_held else 0.0) + sin(_t * 12.0) * _flip_wobble * 0.4
	var pos := item_pos + (Vector2(0, bob) if not item_on_flame else Vector2.ZERO)
	draw_set_transform(pos, sway, Vector2.ONE)
	# 有贴图：直接画（烧泡/焦边/高光叠加照旧程序叠）
	var loot_tex: Texture2D = tex_of(loot_kind)
	if loot_tex != null:
		var ts := loot_tex.get_size()
		var fit := 118.0 / maxf(ts.x, ts.y)
		var ds := ts * fit
		draw_texture_rect(loot_tex, Rect2(-ds / 2, ds), false)
		if tier == "fine":
			for i2 in 3:
				draw_line(Vector2(-40 + i2 * 34, -30), Vector2(-16 + i2 * 34, 26), Color(1, 1, 1, 0.28), 2.5)
		if blisters:
			for i2 in 6:
				var p2 := Vector2(sin(i2 * 2.1) * 44.0, cos(i2 * 1.7) * 30.0 - 6.0)
				draw_circle(p2, (4.0 + (i2 % 3)), Color("#5c4a2c"))
				draw_circle(p2, 2.2, Color("#3a2c1c"))
		if charred and loot_kind == "herb":
			draw_line(Vector2(-4, -46), Vector2(6, -38), Color("#2b2018"), 4.0)
		draw_set_transform(Vector2.ZERO)
		return
	var outline := Color("#2b1c10")
	match loot_kind:
		"tusk":
			var pts := PackedVector2Array([
				Vector2(-54, 40), Vector2(-22, -28), Vector2(12, -46),
				Vector2(52, -4), Vector2(28, 42),
			])
			draw_colored_polygon(pts, Color("#e8dcc4"))
			draw_polyline(pts + PackedVector2Array([pts[0]]), outline, 3.0, true)
			draw_line(Vector2(-28, 6), Vector2(22, 18), Color("#b8a888"), 3.0)
		"herb":
			draw_line(Vector2(0, 46), Vector2(0, -16), Color("#4a6b3a"), 5.0)
			for off in [Vector2(-32, -4), Vector2(0, -30), Vector2(30, -8)]:
				var leaf := PackedVector2Array([
					Vector2(0, 0) + off, Vector2(0, 0) + off + Vector2(15, -17),
					Vector2(0, 0) + off + Vector2(29, 5), Vector2(0, 0) + off + Vector2(15, 16),
				])
				draw_colored_polygon(leaf, Color("#6a8f4a"))
				draw_polyline(leaf + PackedVector2Array([leaf[0]]), outline, 2.0, true)
		"crystal":
			var pts := PackedVector2Array([
				Vector2(0, -52), Vector2(28, -24), Vector2(42, 14),
				Vector2(0, 48), Vector2(-42, 14), Vector2(-28, -24),
			])
			draw_colored_polygon(pts, Color("#7ab8c8"))
			draw_polyline(pts + PackedVector2Array([pts[0]]), outline, 3.0, true)
			draw_line(Vector2(0, -52), Vector2(0, 48), Color("#a8dce8"), 3.0)
		"letter":
			draw_rect(Rect2(-48, -36, 96, 72), Color("#d8cba8"))
			draw_rect(Rect2(-48, -36, 96, 72), outline, 3.0)
			for i in 4:
				draw_line(Vector2(-34, -18 + i * 14), Vector2(34, -18 + i * 14), Color("#8a7a5f"), 2.5)
		"horn":
			var pts := PackedVector2Array([
				Vector2(-60, 38), Vector2(-18, -42), Vector2(22, -54),
				Vector2(56, -18), Vector2(28, 42),
			])
			draw_colored_polygon(pts, Color("#c8b088"))
			draw_polyline(pts + PackedVector2Array([pts[0]]), outline, 3.0, true)
		_:
			var pts := PackedVector2Array([
				Vector2(-50, -18), Vector2(-15, -44), Vector2(26, -38),
				Vector2(52, -4), Vector2(36, 32), Vector2(-20, 40),
			])
			draw_colored_polygon(pts, Color("#8a7a5f"))
			draw_polyline(pts + PackedVector2Array([pts[0]]), outline, 3.0, true)
	# 品质特征叠加：上乘高光 / 劣质磕点 / 假货烧泡 / 草木焦边
	if tier == "fine":
		for i in 3:
			draw_line(Vector2(-40 + i * 34, -30), Vector2(-16 + i * 34, 26), Color(1, 1, 1, 0.28), 2.5)
	elif tier == "inferior":
		for i in 5:
			draw_circle(Vector2(-38 + i * 20.0, -14 + (i % 3) * 22.0), 2.2, Color(0, 0, 0, 0.35))
	if blisters:
		for i in 6:
			var p := Vector2(sin(i * 2.1) * 44.0, cos(i * 1.7) * 30.0 - 6.0)
			draw_circle(p, (4.0 + (i % 3)), Color("#5c4a2c"))
			draw_circle(p, 2.2, Color("#3a2c1c"))
	if charred and loot_kind == "herb":
		draw_line(Vector2(-4, -46), Vector2(6, -38), Color("#2b2018"), 4.0)
	draw_set_transform(Vector2.ZERO)


## 搁在台面上的放大镜（铜框 + 玻璃高光 + 木柄）
func _draw_lens_idle() -> void:
	var lp := lens_home
	if lens_on and has_lens_pos:
		return  # 已拿起：跟随鼠标的那只在 _draw_lens 里画
	var lens_tex: Texture2D = tex_of("lens")
	if lens_tex != null:
		var d := lens_tex.get_size() * 0.5
		draw_texture_rect(lens_tex, Rect2(lp - d / 2, d), false)
		return
	draw_circle(lp, 24.0, Color(0.95, 0.92, 0.82, 0.30))
	draw_arc(lp, 24.0, 0, TAU, 32, Color("#c9a046"), 5.0)
	draw_arc(lp, 24.0, -PI * 0.8, -PI * 0.3, 12, Color(1, 1, 1, 0.5), 2.0)
	draw_line(lp + Vector2(17, 17), lp + Vector2(38, 38), Color("#6d4a2c"), 6.0)
	draw_circle(lp + Vector2(38, 38), 6.0, Color("#8a6a3a"))


func weigh() -> void:
	if revealed["weight"] or weighed:
		return
	weighed = true
	weight_value = int(round(KIND_BASE_WEIGHT.get(loot_kind, 7.0) * TIER_MULT[tier]))
	_play("scale")
	var tw := create_tween()
	tw.tween_property(self, "scale_anim", 1.0, 0.9).from(0.0)
	tw.tween_callback(func():
		if not revealed["weight"]:
			revealed["weight"] = true
			inspected.emit("weight")
	)
	queue_redraw()


func toggle_lens() -> void:
	lens_on = not lens_on
	has_lens_pos = true
	lens_pos = lens_home
	queue_redraw()


func start_flame() -> void:
	flame_on = true


func stop_flame() -> void:
	flame_on = false
	item_on_flame = false  # 底栏熄灭同样撤火


func _draw_lens(lp: Vector2) -> void:
	var r := 44.0
	# 镜片内：微观纹理（按品质：假货平行刮痕+接缝 / 正常有机纹 / 上乘细纹+戳记）
	draw_circle(lp, r, Color("#f2e8d0"))
	draw_arc(lp, r, 0, TAU, 40, Color("#c9a046"), 4.0)
	var prev := lp + Vector2(-r + 8, 0)
	for i in 14:
		var p := lp + Vector2(-r + 8 + (i + 1) * (2.0 * r - 16.0) / 13.0, sin(i * 1.7) * (r - 10))
		if tier == "fake":
			draw_line(prev, p, Color(0.45, 0.38, 0.28, 0.8), 2.0)
		else:
			draw_line(prev, p, Color(0.45, 0.38, 0.28, 0.5), 1.5)
		prev = p
	var seam := lp + (hotspot - lp).normalized() * (r * 0.5)
	if tier == "fake":
		draw_arc(seam, 16.0, 0.2, PI * 1.4, 20, Color(0.35, 0.28, 0.18, 0.9), 2.5)
		draw_string(UITheme.ui_font(), seam + Vector2(20, -14), "接缝", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(0.35, 0.25, 0.15))
	elif tier == "fine":
		draw_string(UITheme.ui_font(), seam + Vector2(16, -14), "戳记", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(0.45, 0.32, 0.15))
	draw_line(lp + Vector2(r * 0.7, r * 0.7), lp + Vector2(r * 1.4, r * 1.4), Color("#6d4a2c"), 6.0)
	draw_circle(lp + Vector2(r * 1.4, r * 1.4), 7.0, Color("#8a6a3a"))
