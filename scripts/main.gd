extends Control
## Screen layout, levels and score.
const TITLE := "Glint"
const VERSION := "Version 15"   # shown on screen; raise it with every build
const MOVES := 25
const FIRST_TARGET := 1200
const TARGET_STEP := 100
const RUSH_TIME := 60.0
const MOVE_BONUS := {"classic": 50, "reveal": 100} # points for each move left over

var mode := "classic"
var playing := false        # false while the title screen is up
var level := 1
var time_left := 0.0        # Rush
var run := ""               # names this run on the score list
## Where the player is in each mode with levels.
var progress := {"classic": {"level": 1, "best": 1, "total": 0, "run": ""}, "reveal": {"level": 1, "best": 1, "total": 0, "run": ""}}
var title: TitleScreen
var list: ScoresScreen
var name_box: NameBox
var _tick := 0
var _toasting: Tween
var score := 0
var shown_score := 0.0
var moves := MOVES
var energy := 0.0
var flash := 0.0
var _taps := 0
var _tapped := 0
var _test_turn := false
var tall := false            # phone held upright, or any window taller than it is wide
var stage := Control.new()   # 1600x900 when wide, 900 by the full height when tall
var board := Board.new()
var pics: PicturesScreen
var _base := TextureRect.new()
var backdrop := Backdrop.new()
var _win: Control            # the bar shown over the revealed picture
var _shows: Array = []       # everything that fades away for the reveal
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
	_ui.version = UI.label(stage, VERSION, Rect2(), 18, 600, Color("ffe2a0"))
	_ui.version.add_theme_constant_override("outline_size", 8)
	_ui.version.add_theme_color_override("font_outline_color", Color(.09, 0, .045, .85))
	_ui.version.mouse_filter = MOUSE_FILTER_STOP
	_ui.version.gui_input.connect(func(e): # three quick taps on the version number, for phones
		if e is InputEventMouseButton and e.pressed:
			var now := Time.get_ticks_msec()
			_taps = _taps + 1 if now - _tapped < 600 else 1
			_tapped = now
			if _taps == 3:
				_taps = 0
				_test_turn = not _test_turn
				_test_bomb(not _test_turn))
	_end_card()
	_win_bar()
	_shows = [_ui.title, _ui.stats, _ui.side, _ui.version]
	title = TitleScreen.new()
	stage.add_child(title)
	title.play.connect(begin)
	title.restart.connect(_start_over)
	title.scores.connect(func(): list.open(mode))
	title.pictures.connect(_open_pics)
	title.sound.connect(func(): _sound(); _update_title())
	list = ScoresScreen.new()
	stage.add_child(list)
	list.rename.connect(func(): name_box.ask(stage.size, list.refresh))
	var sheet := UI.shade(stage)
	pics = PicturesScreen.new()
	sheet.add_child(pics)
	sheet.hide()
	pics.closed.connect(func(): sheet.hide(); board.active = playing and not _end.visible and not _win.visible)
	_ui.sheet = sheet
	name_box = NameBox.new()
	stage.add_child(name_box)
	board.scored.connect(_scored)
	board.move_used.connect(func(): moves -= 1; _show())
	board.bonus.connect(_bonus)
	board.settled.connect(_settled)
	board.message.connect(_toast)
	Packs.changed.connect(_pack_changed)
	_pack_changed()
	var cfg := ConfigFile.new()
	cfg.load("user://settings.cfg")
	for m in progress: # Classic keeps the names it had before there were modes
		var pre: String = "" if m == "classic" else "reveal_"
		for k in progress[m]:
			progress[m][k] = cfg.get_value("game", pre + k, progress[m][k])
		progress[m].level = maxi(1, int(progress[m].level))
		progress[m].best = maxi(progress[m].level, int(progress[m].best))
	Sfx.on = cfg.get_value("game", "sound", true)
	_ui.sound.text = "Sound: on" if Sfx.on else "Sound: off"
	_ui.sound.icon = load("res://art/icons/%s.svg" % ("sound" if Sfx.on else "mute"))
	get_viewport().size_changed.connect(_fit)
	_fit()
	show_title()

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
	Disco.unit = 21.0 if tall else 12.0
	_ui.restart.text = "Restart" if tall else "Restart level"
	_ui.new_game.text = "Menu" if tall else "Main menu"
	for b in [_ui.change, _ui.win_go, _ui.end_go, _ui.win_menu, _ui.end_menu]:
		b.add_theme_font_size_override("font_size", 34 if tall else 21)
	for b in find_children("*", "Button", true, false): # refit the mirrors to the new layout
		b.resized.emit()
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
	if tall:
		UI.put(_ui.win_panel, 40, stage.size.y - 330, 820, 290)
		UI.put(_ui.win_title, 0, 24, 820, 60)
		UI.put(_ui.win_text, 0, 84, 820, 50)
		UI.put(_ui.win_menu, 50, 162, 220, 100)
		UI.put(_ui.win_go, 290, 162, 480, 100)
	else:
		UI.put(_ui.win_panel, 380, 752, 840, 116)
		UI.put(_ui.win_panel, 320, 752, 960, 116)
		UI.put(_ui.win_title, 34, 14, 520, 50)
		UI.put(_ui.win_text, 34, 62, 560, 36)
		UI.put(_ui.win_menu, 604, 24, 116, 68)
		UI.put(_ui.win_go, 734, 24, 200, 68)
	_ui.win_text.add_theme_font_size_override("font_size", 28 if tall else 22)
	for l in [_ui.win_title, _ui.win_text]:
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER if tall else HORIZONTAL_ALIGNMENT_LEFT
	UI.put(_ui.end_panel, (stage.size.x - 600) / 2, (stage.size.y - 390) / 2, 600, 390)
	_ui.toast.position = Vector2((stage.size.x - 800) / 2, board.position.y + Board.SIZE * board.scale.y / 2 - 35)
	pics.place(tall, stage.size)
	title.place(tall, stage.size)
	list.place(tall, stage.size)

func _set_board(x: float, y: float, k: float) -> void:
	board.scale = Vector2.ONE * k
	board.position = Vector2(x, y)
	board.set_meta("home", board.position)

func _text(l: Label, px: int, align: HorizontalAlignment, x: float, y: float, w: float, h: float) -> void:
	l.add_theme_font_size_override("font_size", px)
	l.horizontal_alignment = align
	UI.put(l, x, y, w, h)
	UI.put.call_deferred(l, x, y, w, h) # again once the new text size has settled

func _place_wide() -> void:
	const L := HORIZONTAL_ALIGNMENT_LEFT
	const C := HORIZONTAL_ALIGNMENT_CENTER
	backdrop.dim = .8
	_text(_ui.title, 88, C, 30, 24, 330, 110)
	UI.put(_ui.version, 38, 128, 200, 30)
	UI.put(_ui.stats, 1316, 40, 262, 364)
	_text(_ui.level_cap, 20, L, 20, 14, 100, 30)
	_text(_ui.level, 56, L, 20, 40, 100, 66)
	_text(_ui.moves_cap, 20, L, 126, 14, 126, 30)
	_text(_ui.moves, 56, L, 126, 40, 126, 66)
	_text(_ui.score_cap, 20, L, 20, 118, 100, 30)
	_text(_ui.best, 18, HORIZONTAL_ALIGNMENT_RIGHT, 142, 118, 100, 30)
	_text(_ui.score, 64, L, 20, 142, 222, 76)
	UI.put(_ui.bar, 20, 226, 222, 18)
	_text(_ui.target, 20, L, 20, 248, 222, 30)
	UI.put(_ui.tip, 20, 280, 222, 76)
	_ui.tip.show()
	_set_board(496, (900 - Board.SIZE) / 2, 1)
	UI.put(_ui.side, 1316, 416, 262, 444)
	_text(_ui.pack_cap, 18, L, 20, 10, 222, 28)
	_text(_ui.pack, 22, L, 20, 36, 132, 34)
	UI.put(_ui.prev, 156, 26, 41, 42)
	UI.put(_ui.next, 201, 26, 41, 42)
	for i in 6:
		UI.put(_pack_pics[i], 20 + i * 37.6, 76, 34, 34)
	UI.put(_ui.change, 20, 124, 222, 56)
	UI.put(_ui.restart, 20, 192, 222, 42)
	UI.put(_ui.new_game, 20, 242, 222, 42)
	UI.put(_ui.sound, 20, 292, 222, 42)
	UI.put(_ui.full, 20, 342, 222, 42)
	UI.put(_ui.quit, 20, 392, 222, 42)
	_ui.full.visible = not UI.phone()
	_ui.quit.visible = not UI.phone() and not UI.web()

func _place_tall(h: float) -> void:
	const C := HORIZONTAL_ALIGNMENT_CENTER
	backdrop.dim = .6
	var k := minf(1.06, (h - 684) / (Board.SIZE + 36)) # shrink the board on squat screens
	var frame := (Board.SIZE + 36) * k
	var gap := clampf((h - 644 - frame) / 5, 8, 48)    # share out spare height on long phones
	var y := maxf(gap, (h - 644 - frame - gap * 3) / 2)
	_text(_ui.title, 84, C, 0, y, 900, 104)
	y += 104 + gap
	UI.put(_ui.version, 30, y - 34, 200, 30)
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
	_text(_ui.pack, 30, C, 150, 38, 552, 40)
	UI.put(_ui.prev, 24, 14, 110, 66)
	UI.put(_ui.next, 718, 14, 110, 66)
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
	_lights.material = ShaderMaterial.new()
	_lights.material.shader = load("res://shaders/club.gdshader")
	if UI.phone():
		_lights.material.set_shader_parameter("beams", 4)
		_lights.material.set_shader_parameter("bokeh", 9)
		_lights.material.set_shader_parameter("detail", 2)
	for n in [_base, backdrop, _lights]:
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
	_ui.title.add_theme_constant_override("outline_size", 22)
	_ui.title.add_theme_color_override("font_outline_color", Color(.09, .0, .045, .85))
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
	_ui.moves = UI.label(p, "25", Rect2(), 56, 800)
	_ui.tip = UI.label(p, "Match 4 for a blaster, 5 for\na bomb, an L or T for a\nblast. Then swap specials!", Rect2(30, 566, 270, 80), 18, 400, soft)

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
	_ui.prev = UI.button(p, "", Rect2(), _switch_pack.bind(-1), false, Disco.PLUM, "left")
	_ui.next = UI.button(p, "", Rect2(), _switch_pack.bind(1), false, Disco.PLUM, "right")
	_ui.change = UI.button(p, "Change pictures", Rect2(), _open_pics, true, Disco.PINK, "picture")
	_ui.restart = UI.button(p, "Restart level", Rect2(), start_level_if_idle, false, Disco.GOLD, "restart")
	_ui.new_game = UI.button(p, "Main menu", Rect2(), func(): if not board.busy: show_title(), false, Disco.GREEN, "home")
	_ui.sound = UI.button(p, "Sound: on", Rect2(), _sound, false, Disco.CYAN, "sound")
	_ui.full = UI.button(p, "Full screen", Rect2(), _full, false, Disco.VIOLET, "full")
	_ui.quit = UI.button(p, "Quit", Rect2(), func(): get_tree().quit(), false, Disco.ORANGE, "quit")

func _end_card() -> void:
	_end = UI.shade(stage)
	var p := UI.panel(_end, Rect2(500, 250, 600, 390))
	_ui.end_panel = p
	_ui.end_title = UI.label(p, "", Rect2(0, 34, 600, 70), 54, 800, Color("ff7cb4"))
	_ui.end_score = UI.label(p, "", Rect2(0, 112, 600, 110), 96, 800, Color("ffc93c"))
	_ui.end_text = UI.label(p, "", Rect2(0, 224, 600, 40), 22, 400)
	for l in [_ui.end_title, _ui.end_score, _ui.end_text]:
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_ui.end_menu = UI.button(p, "Menu", Rect2(60, 292, 170, 68), show_title, false, Disco.GREEN)
	_ui.end_go = UI.button(p, "", Rect2(246, 292, 294, 68), start_level, true)
	_end.hide()

func _win_bar() -> void:
	_win = Control.new()
	_win.mouse_filter = MOUSE_FILTER_IGNORE
	stage.add_child(_win)
	_ui.win_panel = UI.panel(_win, Rect2())
	_ui.win_title = UI.label(_ui.win_panel, "", Rect2(), 38, 800, Color("ff7cb4"))
	_ui.win_text = UI.label(_ui.win_panel, "", Rect2(), 22, 400)
	_ui.win_menu = UI.button(_ui.win_panel, "Menu", Rect2(), show_title, false, Disco.GREEN)
	_ui.win_go = UI.button(_ui.win_panel, "Next level", Rect2(), start_level, true)
	_win.hide()

## While the picture is on show, a click on it hides the bar or brings it back.
func _unhandled_input(e: InputEvent) -> void:
	if _win.visible and e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
		var on: bool = not _ui.win_panel.visible
		_ui.win_panel.visible = on

func _input(e: InputEvent) -> void:
	if e is InputEventKey and e.pressed and not e.echo:
		if e.keycode == KEY_F11:
			_full()
		elif e.keycode == KEY_F10 and not UI.web():
			_phone_preview()
		elif e.keycode == KEY_ESCAPE:
			_back()
		elif name_box.visible:
			return
		elif e.keycode == KEY_U and playing and not _ui.sheet.visible:
			_test_bomb(e.shift_pressed)
		elif e.keycode == KEY_H and not UI.phone() and not pics._namer.visible:
			if _ui.sheet.visible:
				pics.close()
			Packs.toggle_hidden()

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST: # Android's back button or swipe
		if title == null or not _back():
			get_tree().quit()

## Escape on a computer, back on a phone. Returns false when there's nothing left to go back from.
func _back() -> bool:
	if name_box.visible:
		name_box._done(false)
	elif list.visible:
		list.hide()
	elif _ui.sheet.visible:
		if pics._namer.visible:
			pics._namer.hide()
		else:
			pics.close()
	elif playing:
		if not board.busy or _win.visible or _end.visible:
			show_title()
	else:
		return false
	return true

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
	_ui.sound.icon = load("res://art/icons/%s.svg" % ("sound" if Sfx.on else "mute"))
	Sfx.play("select")
	_save()

## Hidden: U sets off a bone in the Dogs pack, Shift+U sets off two.
func _test_bomb(two: bool) -> void:
	if not playing or board.busy or not board.active or Packs.hidden:
		return
	if not Packs.look().has("bomber"):
		Packs.open("Dogs")
	board.test_bomb(two)

func _switch_pack(by: int) -> void:
	if not Packs.hidden:
		Packs.cycle(by)
		Sfx.play("select")

func _open_pics() -> void:
	if Packs.hidden:
		return
	board.active = false
	_ui.sheet.show()
	pics.open_screen()

func _pack_changed() -> void:
	_ui.pack.text = Themes.ORDER[0] if Packs.hidden else Packs.current
	_lights.material.set_shader_parameter("club", 1.0 if Packs.look().club else 0.0)
	for i in 6:
		_pack_pics[i].texture = Packs.texture(i)
	if is_node_ready():
		backdrop.show_index(backdrop.index, .5)
		if board.peek.alpha > 0:
			board.peek.show_index(backdrop.index, .5)

# ---------------------------------------------------------------- levels
func target() -> int:
	return FIRST_TARGET + (level - 1) * TARGET_STEP

# ---------------------------------------------------------------- title screen and modes
func show_title() -> void:
	playing = false
	board.active = false
	board.hide()
	_end.hide()
	_win.hide()
	for n in _shows:
		n.hide()
	backdrop.alpha = 1
	board.peek.alpha = 0
	create_tween().tween_property(backdrop, "reveal", .7, .6)
	_update_title()
	title.show()

func _update_title() -> void:
	title.update({"classic": progress.classic.level, "reveal": progress.reveal.level})

func _start_over(m: String) -> void:
	progress[m].level = 1
	progress[m].total = 0
	progress[m].run = ""
	begin(m)

func begin(m: String) -> void:
	mode = m
	playing = true
	title.hide()
	board.show()
	Sfx.play("make")
	start_level()

func start_level_if_idle() -> void:
	if not board.busy:
		start_level()

func start_level() -> void:
	_end.hide()
	_win.hide()
	var picture := randi() % 1000
	if mode == "rush":
		time_left = RUSH_TIME
		run = _new_run()
		moves = 0
	else:
		level = progress[mode].level
		picture = level - 1
		if progress[mode].run == "":
			progress[mode].run = _new_run()
		run = progress[mode].run
		moves = MOVES
	var hide := mode == "reveal"
	var twice := clampi((level - 1) * 6, 0, 42) if hide else 0
	if hide:
		moves = 35 + int(twice * .3)
	board.set_cover(hide, twice, level)
	backdrop.show_index(picture)
	if hide:
		board.peek.show_index(picture, 0.0)
	create_tween().tween_property(backdrop, "alpha", 0.0 if hide else 1.0, .6)
	create_tween().tween_property(backdrop, "reveal", 0.0, .6)
	for n in _shows:
		if not n.visible or n.modulate.a < 1:
			n.show()
			create_tween().tween_property(n, "modulate:a", 1.0, .5)
	score = 0
	shown_score = 0
	board.active = true
	_save()
	_labels()
	_show()
	board.start()

func _new_run() -> String:
	return "%d-%d" % [int(Time.get_unix_time_from_system()), randi() % 100000]

func _save() -> void:
	var cfg := ConfigFile.new()
	cfg.load("user://settings.cfg")
	for m in progress:
		progress[m].best = maxi(progress[m].best, progress[m].level)
		var pre: String = "" if m == "classic" else "reveal_"
		for k in progress[m]:
			cfg.set_value("game", pre + k, progress[m][k])
	cfg.set_value("game", "sound", Sfx.on)
	cfg.save("user://settings.cfg")

func _labels() -> void:
	_ui.level_cap.text = "Best" if mode == "rush" else "Level"
	_ui.moves_cap.text = "Seconds" if mode == "rush" else "Moves left"
	_ui.best.visible = mode != "rush"
	_ui.tip.text = {
		"classic": "Match 4 for a blaster, 5 for\na bomb, an L or T for a\nblast. Then swap specials!",
		"rush": "Match 4 or more to win\nextra seconds. The clock\nwaits while tiles fall.",
		"reveal": "Clear every spot to uncover\nthe picture. Gold corners\nneed clearing twice."}[mode]

func _show() -> void:
	var low := moves <= 5
	if mode == "rush":
		var rows := Scores.rows("rush")
		var top: int = int(rows[0].score) if rows else 0
		_ui.level.text = "%.1fk" % (top / 1000.0) if top >= 1000 else str(top)
		_ui.moves.text = str(ceili(time_left))
		_ui.target.text = "Match 4+ for more time"
		low = time_left <= 10
	else:
		_ui.level.text = str(level)
		_ui.best.text = "Best: %d" % progress[mode].best
		_ui.moves.text = str(moves)
		_ui.target.text = "Target %s" % Scores.commas(target()) if mode == "classic" else "%d left to uncover" % board.covered()
	_ui.moves.add_theme_color_override("font_color", Color("ff5a6e") if low else Color("ffeef4"))
	# four figures or more need smaller type to fit
	_ui.level.add_theme_font_size_override("font_size", (72 if tall else 56) if _ui.level.text.length() < 4 else (56 if tall else 38))

func _scored(points: int, chain: int) -> void:
	score += points
	energy = minf(energy + .25 * chain, 2.2)
	if chain >= 2:
		flash = minf(1.0, .3 + chain * .12)

## Rush: specials and chains put time back on the clock.
func _bonus(made: int, chain: int) -> void:
	if mode != "rush" or time_left <= 0:
		return
	var extra := made * 2 + (1 if chain >= 3 else 0)
	if extra > 0:
		time_left = minf(time_left + extra, 99)
		_toast("+%d seconds" % extra, .45)
		_show()

func _settled() -> void:
	_show()
	match mode:
		"rush":
			if time_left <= 0:
				_time_up()
		"classic":
			if score >= target():
				_reveal()
			elif moves <= 0:
				_lost("You needed %s more" % Scores.commas(target() - score))
		"reveal":
			if board.covered() == 0:
				_reveal()
			elif moves <= 0:
				var n := board.covered()
				_lost("Only %d left to uncover" % n if n <= 12 else "%d left to uncover" % n)

func _lost(why: String) -> void:
	_card("Out of moves", score, why, "Try again")
	Sfx.play("lose")

func _time_up() -> void:
	var place := Scores.add("rush", score, 0, run)
	_show()
	_card("Time's up", score, _place_text(place) if place else "Play again to get on the list", "Play again")
	Sfx.play("win" if place == 1 else "lose")
	_named(place, "rush")

func _place_text(place: int) -> String:
	return "Your new best!" if place == 1 else "Number %d on your list" % place

func _card(head: String, points: int, text: String, go: String) -> void:
	board.active = false
	_ui.end_title.text = head
	_ui.end_score.text = Scores.commas(points)
	_ui.end_text.text = text
	_ui.end_go.text = go
	_save()
	_end.modulate.a = 0
	_end.show()
	create_tween().tween_property(_end, "modulate:a", 1.0, .25)

## The first time a score makes the list, ask who it belongs to.
func _named(place: int, _m: String) -> void:
	if place > 0 and Scores.player() == "" and not get_meta("asked", false):
		set_meta("asked", true)
		await get_tree().create_timer(.9).timeout
		if playing:
			name_box.ask(stage.size, func(): pass)

## The tiles tumble away, the panels fade out and the background is on show.
func _reveal() -> void:
	board.active = false
	var p: Dictionary = progress[mode]
	var extra: int = moves * MOVE_BONUS[mode]
	p.total = int(p.total) + score + extra
	p.level = level + 1
	var place := Scores.add(mode, p.total, level, run)
	_ui.win_title.text = "Level %d complete" % level if mode == "classic" else "Picture %d uncovered" % level
	_ui.win_text.text = "%s, plus %s for spare moves. Total %s" % [Scores.commas(score), Scores.commas(extra), Scores.commas(p.total)]
	energy = 2.2
	_save()
	Sfx.play("win")
	var tw := create_tween().set_parallel()
	for n in _shows:
		tw.tween_property(n, "modulate:a", 0.0, .6).set_delay(.4)
	tw.tween_property(backdrop, "reveal", 1.0, 1.5).set_delay(.3).set_trans(Tween.TRANS_SINE)
	tw.tween_property(backdrop, "alpha", 1.0, .9).set_delay(.2)
	await board.fall_away()
	for n in _shows:
		n.hide()
	await get_tree().create_timer(1.0).timeout
	_ui.win_panel.show()
	_win.modulate.a = 0
	_win.show()
	create_tween().tween_property(_win, "modulate:a", 1.0, .4)
	Packs.backdrop(level) # get the next one ready while this one is on show
	_named(place, mode)

func _toast(t: String, hold := 1.0) -> void:
	_ui.toast.text = t
	if _toasting:
		_toasting.kill()
	_toasting = create_tween()
	_toasting.tween_property(_ui.toast, "modulate:a", 1.0, .12)
	_toasting.tween_interval(hold)
	_toasting.tween_property(_ui.toast, "modulate:a", 0.0, .3)

func _process(dt: float) -> void:
	energy = move_toward(energy, 0, dt * .6)
	_lights.material.set_shader_parameter("energy", energy)
	_lights.material.set_shader_parameter("dim", lerpf(.75, .5, backdrop.reveal))
	flash = move_toward(flash, 0, dt * 1.8)
	_lights.material.set_shader_parameter("flash", flash * flash)
	shown_score = lerpf(shown_score, score, 1 - exp(-10 * dt))
	_ui.score.text = str(roundi(shown_score))
	var full := shown_score / target()
	if mode == "rush":
		full = time_left / RUSH_TIME
		_run_clock(dt)
	elif mode == "reveal":
		full = 1.0 - board.covered() / maxf(1, 64.0 + clampi((level - 1) * 6, 0, 42))
	_ui.fill.size.x = _ui.bar.size.x * clampf(full, 0, 1)

## The Rush clock only runs while the player can move.
func _run_clock(dt: float) -> void:
	if not playing or board.busy or not board.active or time_left <= 0 or list.visible or name_box.visible:
		return
	time_left -= dt
	var now := ceili(time_left)
	if now != _tick:
		_tick = now
		_show()
		if now <= 5 and now > 0:
			Sfx.play("select", 1.4)
	if time_left <= 0:
		time_left = 0
		board.choose(Vector2i(-1, -1))
		_time_up()
