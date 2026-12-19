class_name UiKit
extends RefCounted
## Small helpers for code-built UI with one shared look.

const BG := Color(0.06, 0.16, 0.18, 0.88)
const ACCENT := Color("#b8f24a")
const WARN := Color("#ffb03a")
const DANGER := Color("#ff5a4a")
const MUTED := Color("#9ab0b4")

static var theme: Theme


## The built-in font lacks the HUD symbols (warning, star, arrow, marker).
## Desktop builds borrow them from system fonts; web builds have none, so a
## bundled DejaVu Sans is chained as a fallback for every Control and Label3D.
static func symbol_font() -> Font:
	install_symbol_fallback()
	return ThemeDB.fallback_font


## Chain DejaVu Sans onto the engine's own default font, which every Control,
## Label3D and draw_string call falls back to.
static func install_symbol_fallback() -> void:
	var fonts: Array[Font] = [ThemeDB.fallback_font]
	var d := ThemeDB.get_default_theme()
	if d and d.default_font:
		fonts.append(d.default_font)
	for f in fonts:
		if f.fallbacks.is_empty():
			f.fallbacks = [load("res://fonts/DejaVuSans.ttf") as Font]


static func make_theme(text_scale: float) -> Theme:
	install_symbol_fallback()
	var t := Theme.new()
	t.default_font = symbol_font()
	t.default_font_size = int(17 * text_scale)
	var panel := StyleBoxFlat.new()
	panel.bg_color = BG
	panel.set_corner_radius_all(8)
	panel.set_content_margin_all(10)
	t.set_stylebox("panel", "PanelContainer", panel)
	var btn := StyleBoxFlat.new()
	btn.bg_color = Color(0.1, 0.25, 0.27, 0.95)
	btn.set_corner_radius_all(6)
	btn.set_content_margin_all(8)
	var btn_h := btn.duplicate() as StyleBoxFlat
	btn_h.bg_color = Color(0.2, 0.38, 0.3, 1.0)
	btn_h.border_color = ACCENT
	btn_h.set_border_width_all(2)
	var btn_p := btn_h.duplicate() as StyleBoxFlat
	btn_p.bg_color = Color(0.3, 0.45, 0.2, 1.0)
	var btn_d := btn.duplicate() as StyleBoxFlat
	btn_d.bg_color = Color(0.1, 0.14, 0.15, 0.9)
	t.set_stylebox("normal", "Button", btn)
	t.set_stylebox("hover", "Button", btn_h)
	t.set_stylebox("focus", "Button", btn_h)
	t.set_stylebox("pressed", "Button", btn_p)
	t.set_stylebox("disabled", "Button", btn_d)
	t.set_color("font_disabled_color", "Button", Color(0.5, 0.55, 0.55))
	var bar_bg := StyleBoxFlat.new()
	bar_bg.bg_color = Color(0, 0, 0, 0.55)
	bar_bg.set_corner_radius_all(4)
	var bar_fg := StyleBoxFlat.new()
	bar_fg.bg_color = ACCENT
	bar_fg.set_corner_radius_all(4)
	t.set_stylebox("background", "ProgressBar", bar_bg)
	t.set_stylebox("fill", "ProgressBar", bar_fg)
	t.set_color("font_outline_color", "Label", Color(0, 0, 0, 0.9))
	t.set_constant("outline_size", "Label", 4)
	theme = t
	return t


static func label(text: String, size: int = 0, color: Color = Color.WHITE) -> Label:
	var l := Label.new()
	l.text = text
	if size > 0:
		l.add_theme_font_size_override("font_size", int(size * Settings.text_scale))
	l.add_theme_color_override("font_color", color)
	return l


static func button(text: String, cb: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.pressed.connect(cb)
	b.focus_mode = Control.FOCUS_ALL
	return b


static func bar(color: Color, height: float = 12.0) -> ProgressBar:
	var b := ProgressBar.new()
	b.show_percentage = false
	b.custom_minimum_size = Vector2(0, height)
	b.max_value = 100.0
	var fg := StyleBoxFlat.new()
	fg.bg_color = color
	fg.set_corner_radius_all(4)
	b.add_theme_stylebox_override("fill", fg)
	return b


static func panel() -> PanelContainer:
	return PanelContainer.new()


static func full_rect(c: Control) -> Control:
	c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	return c


## Icon + colour pairs so no warning relies on colour alone.
static func kind_icon(kind: String) -> String:
	match kind:
		"warn": return "⚠"
		"reward": return "★"
		"hint": return "➜"
		"level": return "▲"
	return "•"


static func kind_color(kind: String) -> Color:
	match kind:
		"warn": return WARN
		"reward": return ACCENT
		"hint": return Color("#7ad0ff")
		"level": return Color("#ffe04a")
	return Color.WHITE


## Anchor a control with explicit offsets (robust regardless of parent size).
static func anchor(c: Control, ax: float, ay: float, offset: Vector2, size: Vector2) -> void:
	c.anchor_left = ax
	c.anchor_right = ax
	c.anchor_top = ay
	c.anchor_bottom = ay
	c.offset_left = offset.x
	c.offset_top = offset.y
	c.offset_right = offset.x + size.x
	c.offset_bottom = offset.y + size.y
