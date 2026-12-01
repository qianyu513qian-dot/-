class_name TavernServiceView
extends Control
## 酒馆服务台：橡木吧台上一只铜箍酒杯接在龙头下（麦酒），或烤架架在炭火上（烤肉）。
## 按住龙头出酒、看着液面进金区松手；烤肉看焦色和火候翻面，端上见真章。
## 端上时发 prepared(quality)："perfect" / "good" / "poor" / "burnt"。
## 龙头区域可以直接按住出酒（底栏按钮保留作辅助）。

signal prepared(quality: String)

var order_kind := "ale"  ## "ale" 麦酒 / "meat" 烤肉
var pour_level := 0.0
var pouring := false
var cooking_side := 0  ## 0 反面在下 / 1 正面朝上（当前烤着的一面）
var doneness := [0.0, 0.0]  ## [反面熟度, 正面熟度]
var cooking := true
var side := 0  ## 当前烹饪面（与 cooking_side 同步，绘制肉色用）
var flip_t := 0.0  ## 翻面动画（肉跳起再落下的弧线）
var _t := 0.0

## 素材贴图：textures/ 下放同名 PNG 即自动启用（无图回退程序绘制）
const TEX_FILES := {
	"mug": "res://textures/ale_mug.png", "barrel": "res://textures/ale_barrel.png",
	"grill": "res://textures/grill.png", "meat": "res://textures/meat_raw.png",
	"wood": "res://textures/wood_counter.png",
}
static var _tex_cache := {}


static func tex_of(key: String) -> Texture2D:
	var path: String = TEX_FILES.get(key, "")
	if path == "":
		return null
	if not _tex_cache.has(path):
		_tex_cache[path] = load(path) if ResourceLoader.exists(path) else null
	return _tex_cache[path]
var _sfx: AudioStreamPlayer
var _pour_sfx: AudioStreamPlayer
var tap_rect := Rect2()  ## 龙头热区


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	_sfx = AudioStreamPlayer.new()
	add_child(_sfx)
	_pour_sfx = AudioStreamPlayer.new()
	add_child(_pour_sfx)


func _play(n: String) -> void:
	if _sfx != null:
		_sfx.stream = SFX.get_stream(n)
		_sfx.play()


func setup(kind: String) -> void:
	order_kind = kind
	pour_level = 0.0
	pouring = false
	cooking_side = 0
	side = 0
	flip_t = 0.0
	doneness = [0.0, 0.0]
	queue_redraw()


func start_pour() -> void:
	if pouring:
		return
	pouring = true
	if order_kind == "ale" and _pour_sfx != null:
		_pour_sfx.stream = SFX.get_stream("pour")
		_pour_sfx.play()


func stop_pour() -> void:
	pouring = false
	if _pour_sfx != null:
		_pour_sfx.stop()


func flip_meat() -> void:
	cooking_side = 1 - cooking_side
	side = cooking_side
	flip_t = 0.45
	_play("flip")


func evaluate() -> String:
	var lo: float = minf(doneness[0], doneness[1])
	var hi: float = maxf(doneness[0], doneness[1])
	if order_kind == "ale":
		if pour_level >= 0.70 and pour_level <= 0.88:
			return "perfect"
		if pour_level < 0.45:
			return "poor"
		return "good"
	if lo < 0.35 or hi > 1.05:
		return "burnt"
	if lo >= 0.55 and hi <= 0.90:
		return "perfect"
	return "good"


func _process(delta: float) -> void:
	_t += delta
	if flip_t > 0.0:
		flip_t = maxf(0.0, flip_t - delta)
	if order_kind == "ale" and pouring and pour_level < 1.0:
		pour_level = minf(1.0, pour_level + delta / 2.2)
	if order_kind == "meat" and cooking:
		doneness[cooking_side] = minf(1.15, doneness[cooking_side] + delta / 3.0)
		doneness[1 - cooking_side] = minf(1.0, doneness[1 - cooking_side] + delta / 8.0)
	queue_redraw()


var meat_rect := Rect2()  ## 肉排热区（点击直接翻面）


func _gui_input(event: InputEvent) -> void:
	# 烤肉模式：点架上的肉直接翻面
	if order_kind == "meat" and meat_rect.size != Vector2.ZERO:
		if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
			if meat_rect.has_point(event.position):
				flip_meat()
				queue_redraw()
		return
	if order_kind != "ale" or tap_rect.size == Vector2.ZERO:
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed and tap_rect.has_point(event.position):
			start_pour()
		elif not event.pressed and pouring:
			stop_pour()


func _draw() -> void:
	_draw_wood()
	var c := Vector2(size.x * 0.5, size.y * 0.52)
	if order_kind == "ale":
		_draw_ale(c)
	else:
		_draw_meat(c)


## 橡木吧台：底色 + 横板缝 + 年轮弧 + 暖光 + 暗角（与检验台同源）
func _draw_wood() -> void:
	var wood_tex: Texture2D = tex_of("wood")
	if wood_tex != null:
		draw_texture_rect(wood_tex, Rect2(Vector2.ZERO, size), true)
	else:
		draw_rect(Rect2(Vector2.ZERO, size), Color("#4a3826"))
	for i in 4:
		var y := size.y * (0.18 + 0.2 * i)
		draw_line(Vector2(0, y), Vector2(size.x, y), Color("#3a2c1e"), 2.0)
		draw_line(Vector2(0, y + 2), Vector2(size.x, y + 2), Color("#5a4232"), 1.0)
	for i in 8:
		var x := size.x * (0.1 + 0.11 * i)
		var y2 := size.y * (0.3 + 0.4 * absf(sin(i * 1.9)))
		draw_arc(Vector2(x, y2), 12.0 + 5.0 * (i % 3), 0.5, 2.5, 12, Color(0, 0, 0, 0.10), 1.5)
	for i in 4:
		draw_rect(Rect2(Vector2(size.x * (0.5 - i * 0.1), 0), Vector2(size.x * (0.5 + i * 0.1), size.y * 0.5)), Color(0.91, 0.63, 0.23, 0.05))
	draw_rect(Rect2(Vector2.ZERO, Vector2(size.x, size.y * 0.10)), Color(0, 0, 0, 0.18))
	draw_rect(Rect2(Vector2(0, size.y * 0.92), Vector2(size.x, size.y * 0.08)), Color(0, 0, 0, 0.22))


## 麦酒：铜箍酒桶 + 龙头（可按住）+ 玻璃杯（液面/泡沫/金区带）
func _draw_ale(c: Vector2) -> void:
	# 吧台台沿
	draw_rect(Rect2(Vector2(0, c.y + 118), Vector2(size.x, size.y - c.y - 118)), Color("#5a4232"))
	draw_line(Vector2(0, c.y + 118), Vector2(size.x, c.y + 118), Color("#2b1c10"), 2.0)
	# 酒桶（贴图优先，无图回退程序绘制）
	var barrel := Vector2(c.x - 190, c.y + 30)
	var barrel_tex: Texture2D = tex_of("barrel")
	if barrel_tex != null:
		var bd := barrel_tex.get_size() * 0.62
		draw_texture_rect(barrel_tex, Rect2(barrel - bd / 2, bd), false)
	else:
		draw_rect(Rect2(barrel + Vector2(-26, -46), Vector2(52, 92)), Color("#6d4a2c"))
		draw_arc(barrel + Vector2(0, 0), 26.0, -PI / 2, PI / 2, 16, Color("#5a3f28"), 4.0)
		draw_rect(Rect2(barrel + Vector2(-26, -38), Vector2(52, 6)), Color("#c9a046"))
		draw_rect(Rect2(barrel + Vector2(-26, 32), Vector2(52, 6)), Color("#c9a046"))
	# 龙头（从桶身伸出，可按住的区域）
	var spout := barrel + Vector2(26, -12)
	draw_line(barrel + Vector2(8, -12), spout + Vector2(0, 0), Color("#c9a046"), 5.0)
	draw_circle(spout, 6.0, Color("#c9a046"))
	var drip := pouring
	draw_line(spout, spout + Vector2(0, 10), Color("#8a7a5f"), 3.0)
	tap_rect = Rect2(spout - Vector2(22, 20), Vector2(44, 46))
	# 热区提示：按住时龙头亮起
	if pouring:
		draw_circle(spout, 9.0, Color(0.88, 0.70, 0.33, 0.4))
	# 出酒柱：从龙头到杯口
	var mug_w := 56.0
	var mug_h := 86.0
	var mug_pos := Vector2(c.x - mug_w / 2 + 26, c.y - 8)
	if pouring:
		var stream_x := spout.x + 6
		draw_line(Vector2(stream_x, spout.y + 10), Vector2(mug_pos.x + mug_w / 2, mug_pos.y + 6), Color(0.91, 0.63, 0.23, 0.85), 5.0)
		draw_circle(Vector2(mug_pos.x + mug_w / 2, mug_pos.y + 6), 5.0 + sin(_t * 14.0) * 1.5, Color(0.95, 0.72, 0.30, 0.8))
	# 酒杯（贴图优先：杯身轮廓图，杯内透明便于液面叠加）
	var mug_tex: Texture2D = tex_of("mug")
	if mug_tex != null:
		draw_texture_rect(mug_tex, Rect2(mug_pos, Vector2(mug_w, mug_h)), false)
	# 液体（琥珀渐变：上浅下深）
	var fill_h := mug_h * clampf(pour_level, 0.0, 1.0)
	if fill_h > 3:
		var liquid_top := mug_pos.y + mug_h - fill_h
		for i in 6:
			var t := float(i) / 6
			draw_rect(Rect2(mug_pos.x + 3, liquid_top + fill_h * t, mug_w - 6, fill_h / 6), Color("#e8a03a").lerp(Color("#b5771f"), t), true)
		# 液面高光
		draw_line(Vector2(mug_pos.x + 6, liquid_top + 2), Vector2(mug_pos.x + mug_w - 10, liquid_top + 2), Color(1, 1, 1, 0.3), 2.0)
		# 泡沫
		draw_rect(Rect2(mug_pos.x + 3, liquid_top - 5, mug_w - 6, 5), Color("#f2e8d0"))
	# 金区色带（0.70–0.88）
	var band_top := mug_pos.y + mug_h * (1.0 - 0.88) + 3
	var band_h := mug_h * (0.88 - 0.70)
	draw_rect(Rect2(mug_pos.x + 3, band_top, mug_w - 6, band_h), Color(0.88, 0.70, 0.33, 0.22))
	# 目标线（脉动）
	var target_y := mug_pos.y + mug_h * (1.0 - 0.79)
	var pulse := 0.6 + 0.4 * sin(_t * 5.0)
	draw_line(Vector2(mug_pos.x - 10, target_y), Vector2(mug_pos.x + mug_w + 10, target_y), Color(0.88, 0.70, 0.33, pulse), 2.0)
	# 杯壁与铜箍
	draw_rect(Rect2(mug_pos, Vector2(mug_w, mug_h)), Color("#c9a046"), 2.0, false)
	draw_line(Vector2(mug_pos.x, mug_pos.y + mug_h * 0.35), Vector2(mug_pos.x + mug_w, mug_pos.y + mug_h * 0.35), Color("#c9a046"), 2.0)
	# 台签
	draw_string(UITheme.ui_font(), mug_pos + Vector2(-6, -mug_h - 8), "按住龙头出酒，液面进金区松手", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color("#c7b291"))


## 烤肉：石台炭火烤架（架下炭块红光与焰舌），肉按当前面烤色，翻面有跳起动画
func _draw_meat(c: Vector2) -> void:
	var grill_w := 220.0
	var grill_h := 64.0
	var grill_pos := Vector2(c.x - grill_w / 2, c.y - 26)
	# 烤架贴图（架子+炭床；无图回退程序绘制石台+架条）
	var grill_tex: Texture2D = tex_of("grill")
	if grill_tex != null:
		var gd := grill_tex.get_size()
		var gfit := minf(grill_w / gd.x, (grill_h + 40) / gd.y) * 1.05
		draw_texture_rect(grill_tex, Rect2(grill_pos + Vector2(grill_w / 2, grill_h / 2 + 12) - gd * gfit / 2, gd * gfit), false)
	# 炭火（架下炭块 + 红光 + 焰舌）
	var coal_y := grill_pos.y + grill_h + 6
	for i in 7:
		var cx := grill_pos.x + 14 + i * (grill_w - 28) / 6.0
		var glow := 0.5 + 0.5 * sin(_t * 6.0 + i * 1.3)
		draw_circle(Vector2(cx, coal_y + 10), 7.0, Color(0.55, 0.2, 0.1).lerp(Color(0.91, 0.45, 0.15), glow * 0.7))
		if i % 2 == 0:
			var fh := 10.0 + 6.0 * sin(_t * 8.0 + i * 2.0)
			var fpts := PackedVector2Array([
				Vector2(cx - 5, coal_y + 6), Vector2(cx, coal_y + 6 - fh), Vector2(cx + 5, coal_y + 6),
			])
			draw_colored_polygon(fpts, Color(0.91, 0.63, 0.23, 0.5 + glow * 0.3))
	# 烤架条
	for i in 5:
		var ry := grill_pos.y + (i + 1) * grill_h / 6
		draw_line(Vector2(grill_pos.x - 6, ry), Vector2(grill_pos.x + grill_w + 6, ry), Color("#2b1c10"), 3.0)
	# 肉排（按当前面烤色；翻面时跳起 + 旋转）
	var meat_size := Vector2(grill_w * 0.5, grill_h * 0.62)
	var d := clampf(doneness[side], 0.0, 1.15)
	var meat_col: Color
	if d < 0.55:
		meat_col = Color("#c0504a").lerp(Color("#e8a03a"), d / 0.55)
	elif d <= 0.90:
		meat_col = Color("#e8a03a")
	else:
		meat_col = Color("#e8a03a").lerp(Color("#3a2a20"), clampf((d - 0.90) / 0.25, 0.0, 1.0))
	var hop := sin(clampf(flip_t / 0.45, 0.0, 1.0) * PI) * 26.0
	var rot := sin(clampf(flip_t / 0.45, 0.0, 1.0) * PI) * 0.5
	var meat_center := grill_pos + Vector2(grill_w / 2, grill_h / 2 + 4) - Vector2(0, hop)
	meat_rect = Rect2(meat_center - meat_size / 2 - Vector2(6, 6), meat_size + Vector2(12, 12))
	var pts := PackedVector2Array([
		Vector2(-meat_size.x / 2, -meat_size.y / 2), Vector2(meat_size.x / 2 - 8, -meat_size.y / 2 - 4),
		Vector2(meat_size.x / 2, meat_size.y / 2), Vector2(-meat_size.x / 2 + 6, meat_size.y / 2 + 3),
	])
	draw_set_transform(meat_center, rot, Vector2.ONE)
	var meat_tex: Texture2D = tex_of("meat")
	if meat_tex != null:
		# 浅灰白素底图 × 熟度色（细节纹理保留，颜色随火候变化）
		draw_texture_rect(meat_tex, Rect2(-meat_size / 2, meat_size), false, meat_col)
	else:
		draw_colored_polygon(pts, meat_col)
		draw_polyline(pts + PackedVector2Array([pts[0]]), Color("#3a2a20"), 2.5, true)
	# 焦痕（熟度 > 0.9 画焦格）
	if d > 0.90:
		for i in 3:
			draw_line(Vector2(-meat_size.x / 2 + 8, -10 + i * 10), Vector2(meat_size.x / 2 - 10, -6 + i * 10), Color(0, 0, 0, 0.4), 2.0)
	draw_set_transform(Vector2.ZERO)
	# 双面熟度木签条：金色=完美区（保留作辅助读数，弱化为小签）
	for i in 2:
		var bar_pos := Vector2(grill_pos.x - 40, grill_pos.y - 6 + i * 30)
		draw_rect(Rect2(bar_pos, Vector2(8, 22)), Color("#2b1c10"))
		var dd := clampf(doneness[i], 0.0, 1.15)
		var bar_col := Color("#e0b354") if dd >= 0.55 and dd <= 0.90 else (Color("#c0504a") if dd < 0.55 else Color("#6d4a2c"))
		draw_rect(Rect2(bar_pos.x, bar_pos.y + 22 - 22 * dd / 1.15, 8, 22 * dd / 1.15), bar_col)
		draw_string(UITheme.ui_font(), bar_pos + Vector2(12, 15), ("正" if i == 1 else "反") + "面", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color("#c7b291"))
	# 当前烤的是哪一面
	draw_string(UITheme.ui_font(), grill_pos + Vector2(grill_w - 56, -8), "烤着：%s面" % ("正" if side == 1 else "反"), HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color("#e0b354"))


func _draw_flame(_base: Vector2) -> void:
	pass
