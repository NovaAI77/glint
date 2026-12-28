extends Control
## Screen layout, levels and score.
const TITLE := "Glint"
const MOVES := 25
const FIRST_TARGET := 1000
const TARGET_STEP := 75

var level := 1
var best := 1
var score := 0
var shown_score := 0.0
var moves := MOVES
var energy := 0.0
var tall := false            # phone held upright, or any window taller than it is wide
var stage := Control.new()   # 1600x900 when wide, 900 by the full height when tall
var board := Board.new()
var pics: PicturesScreen
var _base := TextureRect.new()
var _photo := TextureRect.new()
var _lights := ColorRect.new()
var _ui := {}
var _pack_pics: Array = []
var _end: Control

func _ready() -> void:
	theme = UI.theme()
	mouse_filter = MOUSE_FILTER_IGNORE
	if UI.phone():
		Engine.max_fps = 60
	elif not UI.web():
		get_window().min_size = Vector2i(360, 480)
	_backdrop()
	stage.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(stage)
	_left()
	_right()
	stage.add_child(board)
	_ui.toast = UI.label(stage, "", Rect2(400, 420, 800, 70), 40, 800, Color("ffe2a0"))
	_ui.toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_ui.toast.add_theme_constant_override("outline_size", 16)
	_ui.toast.add_theme_color_override("font_outline_color", Color(.2, 0, .08))
	_ui.toast.mouse_filter = MOUSE_FILTER_IGNORE
	_ui.toast.modulate.a = 0
	_end_card()
	var sheet := UI.shade(stage)
	pics = PicturesScreen.new()
	sheet.add_child(pics)
	sheet.hide()
	pics.closed.connect(func(): sheet.hide(); board.active = not _end.visible)
	_ui.sheet = sheet
	board.scored.connect(_scored)
	board.move_used.connect(func(): moves -= 1; _show())
	board.settled.connect(_settled)
	board.message.connect(_toast)
	Packs.changed.connect(_pack_changed)
	_pack_changed()
	var cfg := ConfigFile.new()
	cfg.load("user://settings.cfg")
	level = maxi(1, int(cfg.get_value("game", "level", 1)))
	best = maxi(level, int(cfg.get_value("game", "best", 1)))
	Sfx.on = cfg.get_value("game", "sound", true)
	_ui.sound.text = "Sound: on" if Sfx.on else "Sound: off"
	get_viewport().size_changed.connect(_fit)
	_fit()
	start_level()

## Runs whenever the window or phone changes shape.
func _fit() -> void:
	var w := get_window()
	var want := Vector2i(900, 1600) if w.size.y > w.size.x else Vector2i(1600, 900)
	if w.content_scale_size != want:
		w.content_scale_size = want
	var s := get_viewport_rect().size
	tall = want.y > want.x
	_lights.material.set_shader_parameter("aspect", s.x / s.y)
	theme.default_font_size = 26 if tall else 20
	if tall:
		var top := 0.0
		var bottom := 0.0
		if OS.has_feature("mobile"): # stay clear of the camera notch and the home bar
			var safe := DisplayServer.get_display_safe_area()
			var k := s.y / w.size.y
			top = maxf(0, safe.position.y) * k
			bottom = maxf(0, w.size.y - safe.end.y) * k
		stage.position = Vector2((s.x - 900) / 2, top)
		stage.size = Vector2(900, s.y - top - bottom)
		_place_tall(stage.size.y)
	else:
		stage.position = ((s - Vector2(1600, 900)) / 2).max(Vector2.ZERO).round()
		stage.size = Vector2(1600, 900)
		_place_wide()
	UI.put(_ui.end_panel, (stage.size.x - 600) / 2, (stage.size.y - 390) / 2, 600, 390)
	_ui.toast.position = Vector2((stage.size.x - 800) / 2, board.position.y + Board.SIZE * board.scale.y / 2 - 35)
	pics.place(tall, stage.size)

func _set_board(x: float, y: float, k: float) -> void:
	board.scale = Vector2.ONE * k
	board.position = Vector2(x, y)
	board.set_meta("home", board.position)

func _text(l: Label, px: int, align: HorizontalAlignment, x: float, y: float, w: float, h: float) -> void:
	l.add_theme_font_size_override("font_size", px)
	l.horizontal_alignment = align
	UI.put(l, x, y, w, h)

func _place_wide() -> void:
	const L := HORIZONTAL_ALIGNMENT_LEFT
	const C := HORIZONTAL_ALIGNMENT_CENTER
	_text(_ui.title, 88, C, 36, 40, 330, 110)
	UI.put(_ui.stats, 36, 176, 330, 666)
	_text(_ui.level_cap, 22, L, 30, 22, 150, 34)
	_text(_ui.level, 64, L, 30, 52, 150, 76)
	_text(_ui.best, 18, HORIZONTAL_ALIGNMENT_RIGHT, 150, 22, 150, 34)
	_text(_ui.score_cap, 22, L, 30, 160, 270, 34)
	_text(_ui.score, 76, L, 30, 190, 270, 88)
	UI.put(_ui.bar, 30, 292, 270, 20)
	_text(_ui.target, 20, L, 30, 320, 270, 34)
	_text(_ui.moves_cap, 22, L, 30, 400, 270, 34)
	_text(_ui.moves, 108, L, 30, 432, 270, 120)
	_ui.tip.show()
	_set_board((1600 - Board.SIZE) / 2, (900 - Board.SIZE) / 2, 1)
	UI.put(_ui.side, 1234, 58, 330, 784)
	_text(_ui.pack_cap, 22, L, 30, 22, 270, 34)
	_text(_ui.pack, 28, L, 30, 54, 270, 44)
	for i in 6:
		UI.put(_pack_pics[i], 30 + (i % 3) * 93, 112 + (i / 3) * 93, 84, 84)
	UI.put(_ui.change, 30, 314, 270, 64)
	UI.put(_ui.restart, 30, 446, 270, 54)
	UI.put(_ui.new_game, 30, 512, 270, 54)
	UI.put(_ui.sound, 30, 578, 270, 54)
	UI.put(_ui.full, 30, 644, 270, 54)
	UI.put(_ui.quit, 30, 710, 270, 54)
	_ui.full.visible = not UI.phone()
	_ui.quit.visible = not UI.phone() and not UI.web()

func _place_tall(h: float) -> void:
	const C := HORIZONTAL_ALIGNMENT_CENTER
	var k := minf(1.06, (h - 684) / (Board.SIZE + 36)) # shrink the board on squat screens
	var frame := (Board.SIZE + 36) * k
	var gap := clampf((h - 644 - frame) / 5, 8, 48)    # share out spare height on long phones
	var y := maxf(gap, (h - 644 - frame - gap * 3) / 2)
	_text(_ui.title, 84, C, 0, y, 900, 104)
	y += 104 + gap
	UI.put(_ui.stats, 24, y, 852, 200)
	_text(_ui.level_cap, 28, C, 20, 14, 200, 34)
	_text(_ui.level, 72, C, 20, 44, 200, 84)
	_text(_ui.score_cap, 28, C, 246, 14, 360, 34)
	_text(_ui.score, 80, C, 246, 44, 360, 84)
	_text(_ui.moves_cap, 28, C, 632, 14, 200, 34)
	_text(_ui.moves, 72, C, 632, 44, 200, 84)
	UI.put(_ui.bar, 246, 134, 360, 18)
	_text(_ui.target, 26, C, 246, 156, 360, 32)
	_text(_ui.best, 24, C, 20, 156, 200, 32)
	_ui.tip.hide()
	y += 200 + gap
	_set_board((900 - Board.SIZE * k) / 2, y + 18 * k, k)
	y += frame + gap
	UI.put(_ui.side, 24, y, 852, 340)
	_text(_ui.pack_cap, 22, C, 0, 10, 852, 30)
	_text(_ui.pack, 28, C, 40, 38, 772, 40)
	for i in 6:
		UI.put(_pack_pics[i], 426 - 3 * 84 - 25 + i * 94, 84, 84, 84)
	UI.put(_ui.change, 24, 180, 388, 138)
	UI.put(_ui.restart, 424, 180, 206, 64)
	UI.put(_ui.new_game, 642, 180, 186, 64)
	UI.put(_ui.sound, 424, 254, 404, 64)
	_ui.full.hide()
	_ui.quit.hide()

func _backdrop() -> void:
	var g := GradientTexture2D.new()
	g.gradient = Gradient.new()
	g.gradient.colors = PackedColorArray([Color("3b0a24"), Color("17040e"), Color("080205")])
	g.gradient.offsets = PackedFloat32Array([0, .5, 1])
	g.fill = GradientTexture2D.FILL_RADIAL
	g.fill_from = Vector2(.5, .35)
	g.fill_to = Vector2(1.15, 1)
	g.width = 512
	g.height = 288
	_base.texture = g
	_photo.modulate = Color(.5, .42, .46)
	_lights.material = ShaderMaterial.new()
	_lights.material.shader = load("res://shaders/club.gdshader")
	if UI.phone():
		_lights.material.set_shader_parameter("beams", 4)
		_lights.material.set_shader_parameter("bokeh", 9)
	for n in [_base, _photo, _lights]:
		n.set_anchors_preset(PRESET_FULL_RECT)
		n.mouse_filter = MOUSE_FILTER_IGNORE
		if n is TextureRect:
			n.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			n.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		add_child(n)

func _side(r: Rect2) -> Panel:
	var p := Panel.new()
	p.position = r.position
	p.size = r.size
	p.add_theme_stylebox_override("panel", UI.box(Color(.07, .012, .04, .8), Color("ff2e88", .4), 24))
	stage.add_child(p)
	return p

func _left() -> void:
	_ui.title = UI.label(stage, TITLE, Rect2(), 88, 400, Color("ff5fa6"))
	_ui.title.add_theme_font_override("font", load("res://fonts/monoton-latin-400-normal.woff2"))
	var p := _side(Rect2())
	_ui.stats = p
	var soft := Color("d9a5b6")
	_ui.level_cap = UI.label(p, "Level", Rect2(), 22, 600, soft)
	_ui.level = UI.label(p, "1", Rect2(), 64, 800)
	_ui.best = UI.label(p, "", Rect2(), 18, 400, soft)
	_ui.score_cap = UI.label(p, "Score", Rect2(), 22, 600, soft)
	_ui.score = UI.label(p, "0", Rect2(), 76, 800, Color("ffc93c"))
	_ui.bar = Panel.new()
	_ui.bar.clip_contents = true
	_ui.bar.add_theme_stylebox_override("panel", UI.box(Color("16040c"), Color("ff2e88", .5), 10, 1))
	p.add_child(_ui.bar)
	_ui.fill = Panel.new()
	_ui.fill.size = Vector2(0, 20)
	_ui.fill.add_theme_stylebox_override("panel", UI.box(Color("ff2e88"), Color("ff8fbf"), 10, 1))
	_ui.bar.add_child(_ui.fill)
	_ui.target = UI.label(p, "", Rect2(), 20, 600)
	_ui.moves_cap = UI.label(p, "Moves left", Rect2(), 22, 600, soft)
	_ui.moves = UI.label(p, "25", Rect2(), 108, 800)
	_ui.tip = UI.label(p, "Swap two neighbors to line\nup 3 or more. Chains\nmultiply your score.", Rect2(30, 566, 270, 80), 18, 400, soft)

func _right() -> void:
	var p := _side(Rect2())
	_ui.side = p
	_ui.pack_cap = UI.label(p, "Picture pack", Rect2(), 22, 600, Color("d9a5b6"))
	_ui.pack = UI.label(p, "", Rect2(), 28, 800)
	_ui.pack.clip_text = true
	_ui.pack.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	for i in 6:
		var t := TextureRect.new()
		t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		t.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		p.add_child(t)
		_pack_pics.append(t)
	_ui.change = UI.button(p, "Change pictures", Rect2(), _open_pics, true)
	_ui.restart = UI.button(p, "Restart level", Rect2(), start_level_if_idle)
	_ui.new_game = UI.button(p, "New game", Rect2(), func(): if not board.busy: level = 1; start_level())
	_ui.sound = UI.button(p, "Sound: on", Rect2(), _sound)
	_ui.full = UI.button(p, "Full screen", Rect2(), _full)
	_ui.quit = UI.button(p, "Quit", Rect2(), func(): get_tree().quit())

func _end_card() -> void:
	_end = UI.shade(stage)
	var p := UI.panel(_end, Rect2(500, 250, 600, 390))
	_ui.end_panel = p
	_ui.end_title = UI.label(p, "", Rect2(0, 34, 600, 70), 54, 800, Color("ff7cb4"))
	_ui.end_score = UI.label(p, "", Rect2(0, 112, 600, 110), 96, 800, Color("ffc93c"))
	_ui.end_text = UI.label(p, "", Rect2(0, 224, 600, 40), 22, 400)
	for l in [_ui.end_title, _ui.end_score, _ui.end_text]:
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_ui.end_go = UI.button(p, "", Rect2(170, 290, 260, 66), start_level, true)
	_end.hide()

func _input(e: InputEvent) -> void:
	if e is InputEventKey and e.pressed and not e.echo:
		if e.keycode == KEY_F11:
			_full()
		elif e.keycode == KEY_F10 and not UI.web():
			_phone_preview()
		elif e.keycode == KEY_ESCAPE:
			_back()
		elif e.keycode == KEY_H and not UI.phone() and not pics._namer.visible:
			if _ui.sheet.visible:
				pics.close()
			Packs.toggle_hidden()

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST: # Android's back button or swipe
		if _ui.has("sheet") and _ui.sheet.visible:
			_back()
		else:
			get_tree().quit()

func _back() -> void:
	if not _ui.sheet.visible:
		return
	if pics._namer.visible:
		pics._namer.hide()
	else:
		pics.close()

## F10 on a PC: a phone-shaped window, to try the tall layout.
func _phone_preview() -> void:
	var w := get_window()
	if w.mode == Window.MODE_WINDOWED and tall:
		w.mode = Window.MODE_MAXIMIZED
		return
	w.mode = Window.MODE_WINDOWED
	var h := int(DisplayServer.screen_get_usable_rect(w.current_screen).size.y * .9)
	w.size = Vector2i(h * 9 / 20, h)
	w.move_to_center()

func _full() -> void:
	var w := get_window()
	w.mode = (Window.MODE_WINDOWED if UI.web() else Window.MODE_MAXIMIZED) if w.mode == Window.MODE_FULLSCREEN else Window.MODE_FULLSCREEN

func _sound() -> void:
	Sfx.on = not Sfx.on
	_ui.sound.text = "Sound: on" if Sfx.on else "Sound: off"
	Sfx.play("select")
	_save()

func _open_pics() -> void:
	if Packs.hidden:
		return
	board.active = false
	_ui.sheet.show()
	pics.open_screen()

func _pack_changed() -> void:
	_ui.pack.text = "Classic" if Packs.hidden else Packs.current
	for i in 6:
		_pack_pics[i].texture = Packs.texture(i)
	_photo.texture = Packs.backdrop()
	_photo.visible = Packs.backdrop() != null
	_lights.material.set_shader_parameter("dim", .6 if Packs.backdrop() else 1.0)

# ---------------------------------------------------------------- levels
func target() -> int:
	return FIRST_TARGET + (level - 1) * TARGET_STEP

func start_level_if_idle() -> void:
	if not board.busy:
		start_level()

func start_level() -> void:
	_end.hide()
	score = 0
	shown_score = 0
	moves = MOVES
	board.active = true
	_save()
	_show()
	board.start()

func _save() -> void:
	best = maxi(best, level)
	var cfg := ConfigFile.new()
	cfg.load("user://settings.cfg")
	cfg.set_value("game", "level", level)
	cfg.set_value("game", "best", best)
	cfg.set_value("game", "sound", Sfx.on)
	cfg.save("user://settings.cfg")

func _show() -> void:
	_ui.level.text = str(level)
	_ui.best.text = "Best: %d" % best
	_ui.target.text = "Target %d" % target()
	_ui.moves.text = str(moves)
	_ui.moves.add_theme_color_override("font_color", Color("ff5a6e") if moves <= 5 else Color("ffeef4"))

func _scored(points: int, chain: int) -> void:
	score += points
	energy = minf(energy + .25 * chain, 2.2)

func _settled() -> void:
	if score >= target():
		_finish(true)
	elif moves <= 0:
		_finish(false)

func _finish(won: bool) -> void:
	board.active = false
	_ui.end_title.text = "Level %d complete" % level if won else "Out of moves"
	_ui.end_score.text = str(score)
	if won:
		_ui.end_text.text = "%d %s to spare" % [moves, "move" if moves == 1 else "moves"]
		level += 1
		energy = 2.2
	else:
		_ui.end_text.text = "You needed %d more" % (target() - score)
	_save()
	_ui.end_go.text = "Next level" if won else "Try again"
	Sfx.play("win" if won else "lose")
	_end.modulate.a = 0
	_end.show()
	create_tween().tween_property(_end, "modulate:a", 1.0, .25)

func _toast(t: String) -> void:
	_ui.toast.text = t
	var tw := create_tween()
	tw.tween_property(_ui.toast, "modulate:a", 1.0, .15)
	tw.tween_interval(1.0)
	tw.tween_property(_ui.toast, "modulate:a", 0.0, .3)

func _process(dt: float) -> void:
	energy = move_toward(energy, 0, dt * .6)
	_lights.material.set_shader_parameter("energy", energy)
	shown_score = lerpf(shown_score, score, 1 - exp(-10 * dt))
	_ui.score.text = str(roundi(shown_score))
	_ui.fill.size.x = _ui.bar.size.x * clampf(shown_score / target(), 0, 1)
