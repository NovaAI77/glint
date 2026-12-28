class_name PicturesScreen
extends Control
## The Change pictures screen: packs, the six tiles, the background and the crop editor.
signal closed

var ed := 430.0        # size of the crop editor
var pick := 0
var _cards: Array = []
var _bg_card: Button
var _bg := 0
var _busy := false
var _editor: Control
var _zoom: HSlider
var _status: Label
var _packs: OptionButton
var _ui := {}
var _touch := {}
var _pinching := false
var _name_panel: Panel
var _dialog: FileDialog
var _on_files: Callable
var _namer: Control
var _name_edit: LineEdit
var _name_title: Label
var _name_error: Label
var _on_name: Callable
var _drag := false

func _ready() -> void:
	_ui.panel = UI.panel(self, Rect2())
	var panel: Panel = _ui.panel
	var soft := Color("d9a5b6")
	_ui.title = UI.label(panel, "Change pictures", Rect2(), 42, 800)
	_ui.done = UI.button(panel, "Done", Rect2(), close, true)
	_ui.pack = UI.label(panel, "Pack", Rect2(), 20, 600, soft)
	_packs = OptionButton.new()
	_packs.clip_text = true
	_packs.item_selected.connect(func(i): Packs.open(_packs.get_item_text(i)); _say("Switched to %s." % Packs.current))
	_packs.get_popup().add_theme_constant_override("v_separation", 18)
	panel.add_child(_packs)
	Disco.dress(_packs, Disco.PLUM)
	_ui.new = UI.button(panel, "New pack", Rect2(), func(): _ask("Name the new pack", "", Packs.create), false, Disco.GREEN, "plus")
	_ui.rename = UI.button(panel, "Rename", Rect2(), func(): _ask("Rename this pack", Packs.current, Packs.rename), false, Disco.GOLD, "")
	_ui.load = UI.button(panel, "Load pack", Rect2(), func(): _open(false, _load_pack, false, true), false, Disco.VIOLET, "load")
	_ui.folder = UI.button(panel, "Open folder", Rect2(), func(): OS.shell_open(Packs.dir()), false, Disco.CYAN, "")
	for i in 6:
		var b := _card(panel, Rect2(0, 0, 182, 182), Board.RIMS[i])
		b.pressed.connect(_select.bind(i))
		_cards.append(b)
	_ui.several = UI.button(panel, "Add several", Rect2(), _several, false, Disco.VIOLET, "plus")
	_ui.drop = UI.label(panel, "Or drag picture files onto this window.", Rect2(), 18, 400, soft)
	_bg_card = _card(panel, Rect2(0, 0, 182, 102), Color("ffc93c"))
	_bg_card.pressed.connect(func(): _bg += 1; Sfx.play("select"); _refresh())
	_ui.bg_video = UI.label(_bg_card, "Video", Rect2(0, 0, 182, 102), 22, 600)
	_ui.bg_video.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_ui.bg = UI.label(panel, "Backgrounds", Rect2(), 20, 600)
	_ui.bg_choose = UI.button(panel, "Add", Rect2(), _choose_bg, false, Disco.GREEN, "plus")
	_ui.bg_remove = UI.button(panel, "Remove", Rect2(), func(): Packs.remove_background(_bg); _say("Background removed."), false, Disco.ORANGE, "")
	_editor = Control.new()
	_editor.clip_contents = true
	_editor.draw.connect(_draw_editor)
	_editor.gui_input.connect(_edit_input)
	panel.add_child(_editor)
	_ui.zoom = UI.label(panel, "Zoom", Rect2(), 18, 600, soft)
	_zoom = HSlider.new()
	_zoom.min_value = 1
	_zoom.max_value = 5
	_zoom.step = .02
	_zoom.value_changed.connect(func(v): _crop(v, Vector2.ZERO, false))
	_zoom.drag_ended.connect(func(_c): _commit())
	panel.add_child(_zoom)
	_ui.choose = UI.button(panel, "Choose picture", Rect2(), _choose, true)
	_ui.remove = UI.button(panel, "Remove", Rect2(), func(): Packs.remove_slot(pick); _say("Picture removed."), false, Disco.ORANGE, "")
	_ui.reset = UI.button(panel, "Reset", Rect2(), func(): _zoom.set_value_no_signal(1); Packs.set_crop(pick, 1, .5, .5), false, Disco.GOLD, "restart")
	_status = UI.label(self, "", Rect2(), 20, 600, Color("ffe2a0"))
	_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_dialog = FileDialog.new()
	_dialog.access = FileDialog.ACCESS_FILESYSTEM
	_dialog.use_native_dialog = true
	_dialog.filters = PackedStringArray(["*.jpg,*.jpeg,*.png,*.webp,*.bmp;Pictures"])
	_dialog.min_size = Vector2i(860, 600)
	_dialog.current_dir = OS.get_system_dir(OS.SYSTEM_DIR_PICTURES)
	_dialog.file_selected.connect(func(p): _on_files.call(PackedStringArray([p])))
	_dialog.files_selected.connect(func(p): _on_files.call(p))
	add_child(_dialog)
	_build_namer()
	Packs.changed.connect(_refresh)
	get_window().files_dropped.connect(_dropped)
	get_window().focus_entered.connect(_refocus)
	_refresh()

func place(tall: bool, area: Vector2) -> void:
	size = area
	_editor.custom_minimum_size = Vector2.ZERO
	var phone := UI.phone()
	_ui.folder.visible = not tall and not phone and not UI.web()
	_ui.drop.visible = not tall and not phone
	_ui.new.text = "New" if tall else "New pack"
	_ui.load.text = "Load" if tall else "Load pack"
	if tall:
		var top := maxf(16, (area.y - 1370) / 2)
		UI.put(_ui.panel, 20, top, 860, 1286)
		UI.put(_ui.title, 36, 26, 560, 64)
		UI.put(_ui.done, 654, 26, 170, 68)
		_ui.pack.hide()
		UI.put(_packs, 36, 114, 300, 60)
		UI.put(_ui.new, 350, 114, 146, 60)
		UI.put(_ui.load, 510, 114, 156, 60)
		UI.put(_ui.rename, 680, 114, 144, 60)
		ed = 500
		UI.put(_editor, 180, 196, ed, ed)
		UI.put(_ui.zoom, 36, 710, 74, 56)
		UI.put(_zoom, 116, 710, 708, 56)
		UI.put(_ui.choose, 36, 778, 340, 70)
		UI.put(_ui.remove, 390, 778, 210, 70)
		UI.put(_ui.reset, 614, 778, 210, 70)
		for i in 6:
			_cards[i].position = Vector2(36 + (i % 3) * 196, 876 + (i / 3) * 196)
		UI.put(_ui.several, 640, 876, 184, 70)
		UI.put(_ui.bg, 640, 952, 184, 34)
		_bg_card.position = Vector2(641, 990)
		UI.put(_ui.bg_choose, 640, 1102, 184, 70)
		UI.put(_ui.bg_remove, 640, 1184, 184, 70)
		UI.put(_status, 20, top + 1290, 860, 64)
		UI.put(_name_panel, 180, maxf(60, area.y * .16), 540, 290) # above the keyboard
	else:
		UI.put(_ui.panel, 150, 60, 1300, 780)
		UI.put(_ui.title, 44, 26, 600, 60)
		UI.put(_ui.done, 1106, 30, 150, 54)
		_ui.pack.show()
		UI.put(_ui.pack, 44, 112, 60, 48)
		UI.put(_packs, 100, 112, 300, 48)
		UI.put(_ui.new, 416, 112, 156, 48)
		UI.put(_ui.load, 588, 112, 160, 48)
		UI.put(_ui.rename, 764, 112, 120, 48)
		UI.put(_ui.folder, 900, 112, 160, 48)
		ed = 430
		UI.put(_editor, 826, 186, ed, ed)
		UI.put(_ui.zoom, 826, 628, 60, 40)
		UI.put(_zoom, 892, 628, 364, 40)
		UI.put(_ui.choose, 826, 684, 190, 52)
		UI.put(_ui.remove, 1028, 684, 110, 52)
		UI.put(_ui.reset, 1150, 684, 106, 52)
		for i in 6:
			_cards[i].position = Vector2(44 + (i % 3) * 196, 186 + (i / 3) * 196)
		UI.put(_ui.several, 44, 584, 182, 48)
		UI.put(_ui.drop, 244, 584, 400, 48)
		_bg_card.position = Vector2(44, 650)
		UI.put(_ui.bg, 244, 650, 460, 36)
		UI.put(_ui.bg_choose, 244, 700, 116, 48)
		UI.put(_ui.bg_remove, 372, 700, 116, 48)
		UI.put(_status, 150, 842, 1300, 52)
		UI.put(_name_panel, 530, 120 if phone else 300, 540, 290)
	_status.add_theme_font_size_override("font_size", 26 if tall else 20)
	_editor.queue_redraw()

## Two fingers on the picture zoom it.
func _input(e: InputEvent) -> void:
	if not is_visible_in_tree():
		return
	if e is InputEventScreenTouch:
		if e.pressed:
			_touch[e.index] = e.position
		else:
			_touch.erase(e.index)
			if _pinching:
				_commit()
				if _touch.is_empty():
					_pinching = false
		if _touch.size() == 2:
			var a: Vector2 = _touch.values()[0]
			var b: Vector2 = _touch.values()[1]
			var box := _editor.get_global_rect()
			_pinching = box.has_point(a) and box.has_point(b) and Packs.slots[pick] != null
			_drag = false
	elif e is InputEventScreenDrag and e.index in _touch:
		var before := _spread()
		_touch[e.index] = e.position
		if _pinching and _touch.size() == 2 and before > 1:
			_crop(Packs.slots[pick].zoom * _spread() / before, Vector2.ZERO, false)
			_zoom.set_value_no_signal(Packs.slots[pick].zoom)

func _spread() -> float:
	return _touch.values()[0].distance_to(_touch.values()[1]) if _touch.size() == 2 else 0.0

func _card(parent: Control, r: Rect2, rim: Color) -> Button:
	var b := Button.new()
	b.position = r.position
	b.size = r.size
	for s in ["normal", "hover", "pressed", "focus"]:
		b.add_theme_stylebox_override(s, UI.box(Color(0, 0, 0, .35), Color(rim, .45 if s == "normal" else .9), 16, 3))
	var t := TextureRect.new()
	t.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 9)
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	t.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	t.mouse_filter = MOUSE_FILTER_IGNORE
	t.name = "pic"
	b.add_child(t)
	parent.add_child(b)
	return b

func open_screen() -> void:
	show()
	_say("Add a picture to make your own version of this pack." if Packs.is_built_in() else "")
	Packs.reload()

func close() -> void:
	_commit()
	hide()
	closed.emit()

func _refocus() -> void:
	if is_visible_in_tree() and not _drag and not _dialog.visible:
		Packs.reload()

func _say(t: String) -> void:
	_status.text = t

func _select(i: int) -> void:
	pick = i
	Sfx.play("select")
	_refresh()

func _refresh() -> void:
	_packs.clear()
	for n in Packs.all():
		_packs.add_item(n)
		if n == Packs.current:
			_packs.select(_packs.item_count - 1)
	for i in 6:
		var pic: TextureRect = _cards[i].get_node("pic")
		pic.texture = Packs.texture(i)
		pic.modulate = Color.WHITE if Packs.slots[i] != null else Color(1, 1, 1, .4)
		var on := i == pick
		_cards[i].add_theme_stylebox_override("normal", UI.box(Color(0, 0, 0, .35),
				Color("fff0c2") if on else Color(Board.RIMS[i], .45), 16, 5 if on else 3))
	var own := not Packs.backgrounds.is_empty()
	_bg = _bg % Packs.backdrop_count()
	var video := Packs.backdrop_key(_bg).get_extension().to_lower() in Packs.CLIPS
	_ui.bg_video.visible = video
	_bg_card.get_node("pic").texture = null if video else Packs.backdrop(_bg)
	_bg_card.get_node("pic").modulate = Color.WHITE if own else Color(1, 1, 1, .5)
	_ui.bg.text = "Scene %d of %d" % [_bg + 1, Packs.backdrop_count()]
	if size.x > 1000:
		_ui.bg.text = "Background %d of %d%s" % [_bg + 1, Packs.backdrop_count(), "" if own else " (built in)"]
	var has: bool = Packs.slots[pick] != null
	_ui.choose.text = "Replace picture" if has else "Choose picture"
	_ui.remove.disabled = not has
	_ui.reset.disabled = not has
	_ui.bg_remove.disabled = not own
	_ui.rename.disabled = Packs.is_built_in()
	_ui.folder.disabled = Packs.is_built_in()
	_zoom.editable = has
	_zoom.set_value_no_signal(Packs.slots[pick].zoom if has else 1.0)
	_editor.mouse_default_cursor_shape = CURSOR_DRAG if has else CURSOR_POINTING_HAND
	_editor.queue_redraw()

# ---------------------------------------------------------------- crop editor
func _draw_editor() -> void:
	var r := Rect2(Vector2.ZERO, _editor.size)
	var f := UI.font(600)
	if Packs.slots[pick] == null:
		_editor.draw_texture_rect(Packs.texture(pick), r, false, Color(1, 1, 1, .3))
		_editor.draw_string(f, Vector2(0, ed / 2), "Tap to choose a picture" if UI.phone() else "Click to choose a picture", HORIZONTAL_ALIGNMENT_CENTER, ed, 26)
	else:
		_editor.draw_texture_rect_region(Packs.slots[pick].full, r, Packs.crop_rect(pick))
		_editor.draw_rect(Rect2(0, ed - 40, ed, 40), Color(0, 0, 0, .55))
		_editor.draw_string(f, Vector2(0, ed - 13), "Drag to move, pinch to zoom" if UI.phone() else "Drag to move, scroll to zoom", HORIZONTAL_ALIGNMENT_CENTER, ed, 22)
	_editor.draw_rect(r.grow(-2), Board.RIMS[pick], false, 4)

func _edit_input(e: InputEvent) -> void:
	var s = Packs.slots[pick]
	if e is InputEventMouseButton:
		if s == null:
			if e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
				_choose()
			return
		if e.button_index == MOUSE_BUTTON_LEFT:
			_drag = e.pressed
			if not e.pressed:
				_commit()
		elif e.pressed and e.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
			_crop(s.zoom * (1.08 if e.button_index == MOUSE_BUTTON_WHEEL_UP else 1 / 1.08), Vector2.ZERO, true)
	elif e is InputEventMouseMotion and _drag and not _pinching and s != null:
		_crop(s.zoom, e.relative, false)

func _crop(zoom: float, moved: Vector2, final: bool) -> void:
	var s = Packs.slots[pick]
	if s == null:
		return
	var d := moved * Packs.crop_rect(pick).size.x / ed / Vector2(s.img.get_size())
	Packs.set_crop(pick, zoom, s.x - d.x, s.y - d.y, final)
	_editor.queue_redraw()

func _commit() -> void:
	_drag = false
	var s = Packs.slots[pick]
	if s != null:
		Packs.set_crop(pick, s.zoom, s.x, s.y)

# ---------------------------------------------------------------- choosing files
func _open(many: bool, then: Callable, video := false, zip := false) -> void:
	_dialog.filters = PackedStringArray(["*.jpg,*.jpeg,*.png,*.webp,*.bmp%s;Pictures" % (",*.avi,*.ogv,*.mp4,*.mov,*.webm,*.mkv,*.m4v,*.gif" if video else "")]) if not zip else PackedStringArray(["*.zip;Picture packs"])
	_on_files = then
	if UI.web():
		WebPictures.choose(many, func(p): _on_files.call(p), _say, zip)
		return
	if OS.get_name() == "iOS": # Godot can't open the iPhone photo picker by itself
		_say("In the Files app, put the pack's folder in Glint > pictures." if zip else "In the Files app, put pictures in Glint > pictures > %s > tiles." % Packs.current)
		return
	if OS.get_name() == "Android" and not zip:
		var ask := "android.permission.READ_MEDIA_IMAGES" if int(OS.get_version()) >= 13 else "android.permission.READ_EXTERNAL_STORAGE"
		if not OS.request_permission(ask):
			await get_tree().on_request_permissions_result
	_dialog.file_mode = FileDialog.FILE_MODE_OPEN_FILES if many else FileDialog.FILE_MODE_OPEN_FILE
	_dialog.popup_centered()

func _load_pack(p: PackedStringArray) -> void:
	_say("Loading %s..." % p[0].get_file())
	await get_tree().process_frame
	await get_tree().process_frame
	var said := Packs.load_zip(p[0])
	Packs.incoming.clear()
	_bg = 0
	_refresh()
	_say(said)

func _choose() -> void:
	_open(false, func(p): _say("Picture added. Drag it to set what shows." if Packs.set_slot(pick, p[0]) else Packs.last_error))

func _choose_bg() -> void:
	_open(true, _add_bg, true)

func _add_bg(p: PackedStringArray) -> void:
	Packs.last_error = ""
	var movies := Array(p).filter(func(f): return f.get_extension().to_lower() in Packs.MOVIES)
	if not movies.is_empty() and (_busy or UI.web() or UI.phone()):
		_say("Still converting the last video." if _busy else "Videos only work in the PC version.")
		return
	var n := Packs.add_backgrounds(PackedStringArray(Array(p).filter(func(f): return f not in movies)))
	for m in movies:
		_busy = true
		_say("Converting %s. You can keep playing." % m.get_file())
		if await Packs.add_movie(m):
			n += 1
		_busy = false
	_bg = maxi(0, Packs.backgrounds.size() - 1)
	_refresh()
	if n == 0:
		_say(Packs.last_error)
		return
	_say("%d %s added. They take turns, one per level. %s" % [n, "background" if n == 1 else "backgrounds", Packs.last_error])

func _several() -> void:
	_open(true, _add)

func _add(p: PackedStringArray) -> void:
	Packs.last_error = ""
	var n := Packs.add_several(p)
	var extra := " The game uses 6, so the rest were skipped." if p.size() > 6 and n == 6 else ""
	_say("%d %s added.%s %s" % [n, "picture" if n == 1 else "pictures", extra, Packs.last_error])

func _dropped(p: PackedStringArray) -> void:
	if not is_visible_in_tree() or _namer.visible:
		return
	if p[0].get_extension().to_lower() == "zip":
		_load_pack(p)
		return
	var clips := PackedStringArray(Array(p).filter(func(f): return f.get_extension().to_lower() in Packs.CLIPS + Packs.MOVIES))
	if not clips.is_empty():
		_add_bg(clips)
		return
	if p.size() == 1:
		_say("Picture added." if Packs.set_slot(pick, p[0]) else Packs.last_error)
	else:
		_add(p)

# ---------------------------------------------------------------- naming a pack
func _build_namer() -> void:
	_namer = UI.shade(self)
	var p := UI.panel(_namer, Rect2(530, 300, 540, 290))
	_name_panel = p
	_name_title = UI.label(p, "", Rect2(36, 24, 468, 46), 30, 800)
	_name_edit = LineEdit.new()
	_name_edit.position = Vector2(36, 88)
	_name_edit.size = Vector2(468, 54)
	_name_edit.max_length = 40
	_name_edit.text_submitted.connect(func(_t): _named())
	p.add_child(_name_edit)
	_name_error = UI.label(p, "", Rect2(36, 146, 468, 40), 17, 600, Color("ff9db0"))
	UI.button(p, "Cancel", Rect2(218, 206, 130, 54), func(): _namer.hide())
	UI.button(p, "Save", Rect2(362, 206, 142, 54), _named, true)
	_namer.hide()

func _ask(title: String, text: String, then: Callable) -> void:
	if UI.web() and UI.phone(): # a phone browser only opens its keyboard for its own boxes
		var typed = JavaScriptBridge.eval("prompt(%s, %s)" % [JSON.stringify(title), JSON.stringify(text)], true)
		if typed is String and typed != "":
			var worked: bool = then.call(typed)
			_say("Now using %s." % Packs.current if worked else Packs.last_error)
		return
	_on_name = then
	_name_title.text = title
	_name_edit.text = text
	_name_error.text = ""
	_namer.show()
	_name_edit.grab_focus()
	_name_edit.select_all()

func _named() -> void:
	if _on_name.call(_name_edit.text):
		_namer.hide()
		_say("Now using %s." % Packs.current)
	else:
		_name_error.text = Packs.last_error
