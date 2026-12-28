class_name UI
## Shared look for panels, buttons and text.

## True on a phone or tablet, in the app or in its browser.
static func phone() -> bool:
	return OS.has_feature("mobile") or OS.has_feature("web_android") or OS.has_feature("web_ios")

static func web() -> bool:
	return OS.has_feature("web")

static func font(w := 400) -> Font:
	return load("res://fonts/outfit-latin-%d-normal.woff2" % w)

static func box(bg: Color, line := Color.TRANSPARENT, r := 14, w := 2) -> StyleBoxFlat:
	var b := StyleBoxFlat.new()
	b.bg_color = bg
	b.border_color = line
	b.set_border_width_all(w)
	b.set_corner_radius_all(r)
	b.content_margin_left = 14
	b.content_margin_right = 14
	return b

static func theme() -> Theme:
	var t := Theme.new()
	t.default_font = font(600)
	t.default_font_size = 20
	for c in ["Button", "OptionButton"]:
		t.set_stylebox("normal", c, box(Color("3a0a20"), Color("ff2e88", .55)))
		t.set_stylebox("hover", c, box(Color("5a1032"), Color("ff7cb4")))
		t.set_stylebox("pressed", c, box(Color("2a0616"), Color("ffc93c")))
		t.set_stylebox("disabled", c, box(Color("22070f"), Color(1, 1, 1, .1)))
		t.set_stylebox("focus", c, box(Color.TRANSPARENT, Color("fff0c2", .7)))
		t.set_color("font_color", c, Color("ffeef4"))
		t.set_color("font_hover_color", c, Color.WHITE)
		t.set_color("font_disabled_color", c, Color(1, .9, .95, .35))
	t.set_stylebox("normal", "LineEdit", box(Color("16040c"), Color("ff2e88", .7)))
	t.set_stylebox("focus", "LineEdit", box(Color.TRANSPARENT, Color("ffc93c")))
	t.set_stylebox("panel", "PopupMenu", box(Color("2a0818"), Color("ff2e88", .6), 10))
	t.set_stylebox("hover", "PopupMenu", box(Color("6a1239"), Color.TRANSPARENT, 6))
	var track := box(Color("16040c"), Color("ff2e88", .4), 5, 1)
	track.content_margin_top = 5
	track.content_margin_bottom = 5
	t.set_stylebox("slider", "HSlider", track)
	var fill := box(Color("ff2e88"), Color.TRANSPARENT, 5, 0)
	t.set_stylebox("grabber_area", "HSlider", fill)
	t.set_stylebox("grabber_area_highlight", "HSlider", fill)
	return t

static func label(parent: Node, text: String, r: Rect2, px: int, w := 400, c := Color("ffeef4")) -> Label:
	var l := Label.new()
	l.text = text
	l.position = r.position
	l.size = r.size
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.add_theme_font_override("font", font(w))
	l.add_theme_font_size_override("font_size", px)
	l.add_theme_color_override("font_color", c)
	parent.add_child(l)
	return l

static func button(parent: Node, text: String, r: Rect2, then: Callable, main := false) -> Button:
	var b := Button.new()
	b.text = text
	b.position = r.position
	b.size = r.size
	b.pressed.connect(then)
	b.focus_mode = Control.FOCUS_NONE if phone() else Control.FOCUS_ALL
	if main:
		b.add_theme_stylebox_override("normal", box(Color("e01c70"), Color("ff8fbf")))
		b.add_theme_stylebox_override("hover", box(Color("ff3d8f"), Color("ffe2a0")))
		b.add_theme_stylebox_override("pressed", box(Color("b01255"), Color("ffc93c")))
	parent.add_child(b)
	return b

static func panel(parent: Node, r: Rect2) -> Panel:
	var p := Panel.new()
	p.position = r.position
	p.size = r.size
	var b := box(Color("1b0510", .97), Color("ffc93c", .5), 26)
	b.shadow_color = Color(0, 0, 0, .55)
	b.shadow_size = 30
	p.add_theme_stylebox_override("panel", b)
	parent.add_child(p)
	return p

## A dark sheet that covers the game and stops clicks reaching it.
static func shade(parent: Node) -> Control:
	var c := Control.new()
	c.size = Vector2(1600, 900)
	parent.add_child(c)
	var d := ColorRect.new()
	d.color = Color(.03, 0, .015, .78)
	d.position = Vector2(-3000, -3000)
	d.size = Vector2(7600, 6900)
	c.add_child(d)
	return c

static func put(c: Control, x: float, y: float, w: float, h: float) -> void:
	c.position = Vector2(x, y)
	c.size = Vector2(w, h)
