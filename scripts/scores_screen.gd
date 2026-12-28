class_name ScoresScreen
extends Control
## The top 10 lists.
signal closed
signal rename
const MODES := ["classic", "rush", "reveal"]
var mode := "classic"
var mark := ""      # the run to light up
var _sheet: Control
var _panel: Panel
var _tabs := {}
var _rows: Array = []
var _title: Label
var _note: Label
var _done: Button
var _name: Button

func _ready() -> void:
	_sheet = UI.shade(self)
	_panel = UI.panel(_sheet, Rect2())
	_title = UI.label(_panel, "Top scores", Rect2(), 44, 800)
	for m in MODES:
		_tabs[m] = UI.button(_panel, m.capitalize(), Rect2(), func(): mode = m; Sfx.play("select"); refresh(), false, {"classic": Disco.PINK, "rush": Disco.ORANGE, "reveal": Disco.VIOLET}[m])
	for i in Scores.KEEP:
		var r := []
		for k in 4:
			r.append(UI.label(_panel, "", Rect2(), 24, 600))
		_rows.append(r)
	_note = UI.label(_panel, "", Rect2(), 24, 400, Color("d9a5b6"))
	_note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_name = UI.button(_panel, "Change name", Rect2(), func(): rename.emit(), false, Disco.CYAN)
	_done = UI.button(_panel, "Done", Rect2(), func(): hide(); closed.emit(), true)
	hide()

func open(m: String, run := "") -> void:
	mode = m
	mark = run
	refresh()
	show()

func refresh() -> void:
	var list := Scores.rows(mode)
	for m in MODES:
		_tabs[m].modulate = Color.WHITE if m == mode else Color(.5, .45, .5)
	for i in Scores.KEEP:
		var on := i < list.size()
		for l in _rows[i]:
			l.visible = on
		if not on:
			continue
		var d: Dictionary = list[i]
		var c := Color("ffc93c") if d.run == mark and mark != "" else Color("ffeef4")
		var texts := [str(i + 1), d.name if d.name != "" else "Player", "" if mode == "rush" else "level %d" % d.level, Scores.commas(int(d.score))]
		for k in 4:
			_rows[i][k].text = texts[k]
			_rows[i][k].add_theme_color_override("font_color", c if k != 2 and k != 0 else Color("d9a5b6"))
	_note.visible = list.is_empty()
	_note.text = {"classic": "No scores yet. Finish a level to get on the list.", "rush": "No scores yet. Play a round of Rush.", "reveal": "No scores yet. Uncover a picture to get on the list."}[mode]

func place(tall: bool, area: Vector2) -> void:
	size = area
	var w := 820.0 if tall else 760.0
	var h := minf(1230 if tall else 800, area.y - 40)
	UI.put(_panel, (area.x - w) / 2, (area.y - h) / 2, w, h)
	UI.put(_title, 40, 22, 500, 64)
	var bh := 76.0 if tall else 52.0
	for i in 3:
		UI.put(_tabs[MODES[i]], 40 + i * (w - 80 + 14) / 3, 100, (w - 80 - 28) / 3, bh)
	var top := 100 + bh + 22
	var step := (h - top - bh - 56) / Scores.KEEP
	for i in Scores.KEEP:
		var y := top + i * step
		var px := 30 if tall else 24
		for l in _rows[i]:
			l.add_theme_font_size_override("font_size", px)
		UI.put(_rows[i][0], 40, y, 60, step)
		UI.put(_rows[i][1], 104, y, w * .38, step)
		UI.put(_rows[i][2], w * .52, y, w * .2, step)
		UI.put(_rows[i][3], w - 40 - w * .26, y, w * .26, step)
		_rows[i][3].horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		_rows[i][2].add_theme_font_size_override("font_size", px - 6)
	UI.put(_note, 20, h * .42, w - 40, 60)
	UI.put(_name, 40, h - bh - 30, 270 if tall else 200, bh)
	UI.put(_done, w - 40 - (270 if tall else 200), h - bh - 30, 270 if tall else 200, bh)
