class_name UITheme
extends RefCounted
## 全局字体（中文走系统字体）与暖棕色 UI 主题工具。不依赖其它自建脚本，避免循环引用。


static var _font: SystemFont


static func ui_font() -> Font:
	if _font == null:
		_font = SystemFont.new()
		_font.font_names = PackedStringArray(["Microsoft YaHei UI", "Microsoft YaHei", "SimHei"])
	return _font


static func ink() -> Color:
	return Color("#f2e5cc")


static func ink_dim() -> Color:
	return Color("#c7b291")


static func accent() -> Color:
	return Color("#e0b354")


static func panel_box(alpha := 0.93) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.16, 0.10, 0.055, alpha)
	sb.border_color = Color("#e0b354")
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(10)
	sb.content_margin_left = 16.0
	sb.content_margin_right = 16.0
	sb.content_margin_top = 12.0
	sb.content_margin_bottom = 12.0
	return sb


static func button_box(bg: Color) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = Color("#8a6a3a")
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(6)
	sb.content_margin_left = 10.0
	sb.content_margin_right = 10.0
	sb.content_margin_top = 6.0
	sb.content_margin_bottom = 6.0
	return sb


static func make_theme() -> Theme:
	var th := Theme.new()
	th.default_font = ui_font()
	th.default_font_size = 15
	th.set_stylebox("panel", "PanelContainer", panel_box())
	th.set_stylebox("panel", "Panel", panel_box(0.85))
	# 次按钮：深底细金边（默认 Button）；主按钮 PrimaryButton：更亮的金棕填充
	th.set_stylebox("normal", "Button", button_box(Color(0.30, 0.19, 0.10, 0.95)))
	th.set_stylebox("hover", "Button", button_box(Color(0.44, 0.29, 0.14, 0.98)))
	th.set_stylebox("pressed", "Button", button_box(Color(0.22, 0.14, 0.075, 0.98)))
	th.set_stylebox("focus", "Button", StyleBoxEmpty.new())
	th.set_type_variation("PrimaryButton", "Button")
	th.set_stylebox("normal", "PrimaryButton", button_box(Color(0.58, 0.40, 0.16, 0.98)))
	th.set_stylebox("hover", "PrimaryButton", button_box(Color(0.72, 0.51, 0.22, 1.0)))
	th.set_stylebox("pressed", "PrimaryButton", button_box(Color(0.44, 0.30, 0.12, 1.0)))
	th.set_stylebox("focus", "PrimaryButton", StyleBoxEmpty.new())
	th.set_color("font_color", "PrimaryButton", Color("#fff3da"))
	th.set_color("font_hover_color", "PrimaryButton", Color("#ffffff"))
	th.set_font_size("font_size", "Button", 14)
	th.set_color("font_color", "Label", ink())
	th.set_color("font_hover_color", "Button", Color("#ffffff"))
	th.set_color("font_color", "Button", ink())
	th.set_color("default_color", "RichTextLabel", ink_dim())
	return th
