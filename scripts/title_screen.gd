class_name TitleScreen
extends Control
## The opening screen: logo, modes, pack, scores.
signal play(mode: String)
signal restart(mode: String)
signal scores
signal pictures
signal sound
const MODES := ["classic", "rush", "reveal"]
var _logo: Label
var _pack: Label
var _ui := {}
var _subs := {}
var _pics: Array = []
var _again := {}
var _row: Panel

func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	_logo = UI.label(self, "Glint", Rect2(), 200, 400, Color("ff5fa6"))
	_logo.add_theme_font_override("font", load("res://fonts/monoton-latin-400-normal.woff2"))
	_logo.add_theme_constant_override("outline_size", 40)
	_logo.add_theme_color_override("font_outline_color", Color(.09, 0, .045, .85))
	_logo.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var tint := {"classic": Disco.PINK, "rush": Disco.ORANGE, "reveal": Disco.VIOLET}
	for m in MODES:
		var b := UI.button(self, m.capitalize(), Rect2(), func(): play.emit(m), false, tint[m])
		_ui[m] = b
		_subs[m] = Disco.subtitle(b)
		if m != "rush":
			_again[m] = UI.button(self, "", Rect2(), func(): restart.emit(m), false, Disco.GOLD, "restart")
			_again[m].tooltip_text = "Start over from level 1"
	_row = Panel.new()
	_row.add_theme_stylebox_override("panel", UI.box(Color(.07, .012, .04, .8), Color("ff2e88", .4), 24))
	add_child(_row)
	_ui.prev = UI.button(_row, "", Rect2(), func(): Packs.cycle(-1); Sfx.play("select"), false, Disco.PLUM, "left")
	_ui.next = UI.button(_row, "", Rect2(), func(): Packs.cycle(1); Sfx.play("select"), false, Disco.PLUM, "right")
	_pack = UI.label(_row, "", Rect2(), 28, 800)
	_pack.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_pack.clip_text = true
	for i in 6:
		var t := TextureRect.new()
		t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		t.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		_row.add_child(t)
		_pics.append(t)
	_ui.scores = UI.button(self, "Top scores", Rect2(), func(): scores.emit(), false, Disco.GOLD, "trophy")
	_ui.pictures = UI.button(self, "Pictures", Rect2(), func(): pictures.emit(), false, Disco.GREEN, "picture")
	_ui.sound = UI.button(self, "Sound: on", Rect2(), func(): sound.emit(), false, Disco.CYAN, "sound")
	_ui.quit = UI.button(self, "Quit", Rect2(), func(): get_tree().quit(), false, Disco.PLUM, "quit")
	_ui.quit.visible = not UI.phone() and not UI.web()
	Packs.changed.connect(_packs)
	_packs()

func _packs() -> void:
	_pack.text = Themes.ORDER[0] if Packs.hidden else Packs.current
	for i in 6:
		_pics[i].texture = Packs.texture(i)

## levels: how far along the player is in each mode that has levels.
func update(levels: Dictionary) -> void:
	for m in ["classic", "reveal"]:
		_again[m].visible = levels[m] > 1
	_subs.classic.text = "Reach the target. Level %d" % levels.classic
	_subs.rush.text = "60 seconds. Big matches add time"
	_subs.reveal.text = "Uncover the picture. Level %d" % levels.reveal
	_ui.sound.text = "Sound: on" if Sfx.on else "Sound: off"
	_ui.sound.icon = load("res://art/icons/%s.svg" % ("sound" if Sfx.on else "mute"))
	if size.x > 0:
		place(size.x < 1000, size)

func place(tall: bool, area: Vector2) -> void:
	size = area
	var w := 640.0 if tall else 470.0      # mode buttons
	var h := 142.0 if tall else 96.0
	var gap := 26.0 if tall else 18.0
	var x := (area.x - w) / 2
	var logo_h := 280.0 if tall else 230.0
	var rows := 230.0 if tall else 128.0
	var small := 84.0 if tall else 56.0
	var total := logo_h + 30 + (h + gap) * 3 + 14 + rows + gap + small + (small + 16 if tall else 0.0)
	var y := maxf(12, (area.y - total) / 2)
	_logo.add_theme_font_size_override("font_size", 210 if tall else 190)
	UI.put(_logo, 0, y, area.x, logo_h)
	UI.put.call_deferred(_logo, 0, y, area.x, logo_h)
	y += logo_h + 30
	for m in MODES:
		UI.put(_ui[m], x, y, w, h)
		_ui[m].add_theme_font_size_override("font_size", 48 if tall else 34)
		Disco.place_subtitle(_ui[m], _subs[m], 25 if tall else 18)
		if m in _again:
			UI.put(_again[m], x + w + 14, y + (h - small) / 2, 100 if tall else 64, small)
		y += h + gap
	y += 14
	var pw := 820.0 if tall else 640.0
	UI.put(_row, (area.x - pw) / 2, y, pw, rows)
	_pack.add_theme_font_size_override("font_size", 32 if tall else 24)
	UI.put(_pack, 150, 12, pw - 300, 44)
	var s := 118.0 if tall else 56.0
	UI.put(_ui.prev, 20, 14 if tall else 32, 112 if tall else 70, 66 if tall else 62)
	UI.put(_ui.next, pw - (132 if tall else 90), 14 if tall else 32, 112 if tall else 70, 66 if tall else 62)
	for i in 6:
		UI.put(_pics[i], pw / 2 + (i - 3) * (s + 8) + 4, 92 if tall else 60, s, s)
	y += rows + gap
	if tall:
		UI.put(_ui.scores, 40, y, 402, small)
		UI.put(_ui.pictures, 458, y, 402, small)
		UI.put(_ui.sound, 40, y + small + 16, 820, small)
		_ui.quit.hide()
	else:
		var four: bool = not UI.phone() and not UI.web()
		_ui.quit.visible = four
		var list := [_ui.scores, _ui.pictures, _ui.sound] + ([_ui.quit] if four else [])
		var bw := (760.0 - 14 * (list.size() - 1)) / list.size()
		for i in list.size():
			UI.put(list[i], (area.x - 760) / 2 + i * (bw + 14), y, bw, small)
