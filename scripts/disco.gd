class_name Disco
extends ColorRect
## The mirror tile face behind a button. Put it on with Disco.dress(button, color).
const PINK := Color("ff3d92")
const GOLD := Color("e39a0c")
const GREEN := Color("12ac64")
const CYAN := Color("12a0d0")
const VIOLET := Color("8650f5")
const ORANGE := Color("ea6424")
const PLUM := Color("a9477b")
static var unit := 12.0 # size of a mirror; bigger on phones
var _b: Button

static func dress(b: Button, tint: Color, icon := "") -> void:
	var d := Disco.new()
	d._b = b
	d.show_behind_parent = true
	d.mouse_filter = MOUSE_FILTER_IGNORE
	d.material = ShaderMaterial.new()
	d.material.shader = preload("res://shaders/disco.gdshader")
	d.material.set_shader_parameter("tint", tint)
	d.material.set_shader_parameter("seed", randf() * 9.0)
	b.add_child(d)
	for s in ["normal", "hover", "disabled", "pressed", "hover_pressed"]:
		var e := StyleBoxEmpty.new()
		e.content_margin_left = 13 if icon and b.text != "" else 8
		e.content_margin_right = 8
		e.content_margin_top = 5 if "pressed" in s else 0
		e.content_margin_bottom = 0 if "pressed" in s else 6
		b.add_theme_stylebox_override(s, e)
	b.add_theme_font_override("font", UI.font(800))
	b.add_theme_constant_override("outline_size", 9)
	b.add_theme_color_override("font_outline_color", Color(.17, 0, .09, .85))
	for s in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		b.add_theme_color_override(s, Color.WHITE)
	b.add_theme_color_override("font_disabled_color", Color(1, 1, 1, .5))
	if icon:
		b.icon = load("res://art/icons/%s.svg" % icon)
		b.add_theme_constant_override("h_separation", 7)
		b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER if b.text == "" else HORIZONTAL_ALIGNMENT_LEFT
		b.alignment = HORIZONTAL_ALIGNMENT_CENTER
	b.resized.connect(d._fit)
	b.draw.connect(d._state)
	d._fit()

## A second, smaller line of text under the button's own.
static func subtitle(b: Button) -> Label:
	var l := UI.label(b, "", Rect2(), 18, 600, Color("fff0f6"))
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.mouse_filter = MOUSE_FILTER_IGNORE
	l.add_theme_constant_override("outline_size", 7)
	l.add_theme_color_override("font_outline_color", Color(.17, 0, .09, .85))
	return l

static func place_subtitle(b: Button, l: Label, px: int) -> void:
	l.add_theme_font_size_override("font_size", px)
	UI.put(l, 0, b.size.y * .56, b.size.x, px * 1.5)
	UI.put.call_deferred(l, 0, b.size.y * .56, b.size.x, px * 1.5)
	for s in ["normal", "hover", "disabled", "pressed", "hover_pressed"]:
		b.get_theme_stylebox(s).content_margin_bottom = b.size.y * .36

func _fit() -> void:
	size = _b.size
	material.set_shader_parameter("size", size)
	material.set_shader_parameter("cell", unit)
	if _b.icon:
		_b.add_theme_constant_override("icon_max_width", int(minf(_b.size.y * .52, 40 if unit > 15 else 26)))

func _state() -> void: # a button redraws itself whenever its state changes
	var m := _b.get_draw_mode()
	material.set_shader_parameter("glow", 1.0 if m == BaseButton.DRAW_HOVER else 0.0)
	material.set_shader_parameter("down", 1.0 if m == BaseButton.DRAW_PRESSED or m == BaseButton.DRAW_HOVER_PRESSED else 0.0)
	material.set_shader_parameter("off", 1.0 if m == BaseButton.DRAW_DISABLED else 0.0)
