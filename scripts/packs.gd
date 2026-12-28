extends Node
## Picture packs. Everything lives in plain folders the player can open:
##   pictures/<pack name>/tiles/        up to 6 pictures, one for each tile
##   pictures/<pack name>/background/   pictures and videos that take turns behind the board
##   pictures/<pack name>/bomb.jpg      a picture for the bomb, if the pack has its own
##   pictures/<pack name>/pack.json     which picture goes where, and its crop
## Pictures that are removed or replaced are moved to an "unused" folder, never deleted.
signal changed

const EXT := ["png", "jpg", "jpeg", "webp", "bmp"]
const CLIPS := ["avi", "ogv"]                                  # videos the game plays
const MOVIES := ["mp4", "mov", "webm", "mkv", "m4v", "gif"]   # videos it converts first (PC)
const SLOTS := 6
var root := ""
var current := ""
var slots: Array = []          # each is null or {file, zoom, x, y, img, full, tex}
var backgrounds: Array = []    # file names, in the order they take turns
var _seen := {}                # the last few backgrounds loaded
var last_error := ""
var bomb: Texture2D            # the pack's own bomb picture, or null
var loaded := ""               # the zip pack it came from, or "" once it's changed by hand
var hidden := false           # H on a PC: show the built-in tiles instead
var incoming := {}             # pictures handed over by a browser: name -> bytes
var _sync := 0
var _kept: Array = []          # keeps the built-in pictures in memory while they are drawn
var base: String = Themes.ORDER[0] # the built-in pack that fills any gaps

func _ready() -> void:
	root = _find_root()
	var cfg := ConfigFile.new()
	cfg.load("user://settings.cfg")
	var want: String = cfg.get_value("packs", "current", "")
	open(want if want in all() else Themes.ORDER[0])

func _find_root() -> String:
	if UI.web() or (OS.has_feature("mobile") and not OS.has_feature("editor")):
		var own := OS.get_user_data_dir().path_join("pictures")
		DirAccess.make_dir_recursive_absolute(own)
		return own
	var here := ProjectSettings.globalize_path("res://") if OS.has_feature("editor") \
			else OS.get_executable_path().get_base_dir()
	var dir := here.path_join("pictures")
	DirAccess.make_dir_recursive_absolute(dir)
	var probe := FileAccess.open(dir.path_join(".gdignore"), FileAccess.WRITE)
	if probe:
		probe.close()
		return dir
	# The game's own folder is read-only (Program Files, say), so use the user folder.
	dir = OS.get_user_data_dir().path_join("pictures")
	DirAccess.make_dir_recursive_absolute(dir)
	return dir

## The player's own packs.
func list() -> PackedStringArray:
	return PackedStringArray(Array(DirAccess.get_directories_at(root)).filter(func(n): return n not in Themes.ALL))

func all() -> PackedStringArray:
	return PackedStringArray(Themes.ORDER) + list()

func is_built_in() -> bool:
	return current in Themes.ALL

func look() -> Dictionary:
	return Themes.ALL[Themes.ORDER[0] if hidden else base]

func cycle(by: int) -> void:
	var names := all()
	open(names[posmod(names.find(current) + by, names.size())])

## Built-in packs can't be changed, so adding a picture to one starts the player's own version of it.
func _ensure_own() -> void:
	if not is_built_in():
		return
	var n := "My " + current
	if n in list():
		open(n)
	else:
		create(n)

func dir() -> String:
	return root.path_join(current)

func _make_dirs(n: String) -> bool:
	var a := DirAccess.make_dir_recursive_absolute(root.path_join(n).path_join("tiles"))
	var b := DirAccess.make_dir_recursive_absolute(root.path_join(n).path_join("background"))
	return a == OK and b == OK

func clean_name(n: String) -> String:
	return n.strip_edges().validate_filename().replace("_", " ").strip_edges().trim_suffix(".").left(40).strip_edges()

func _taken(n: String) -> bool:
	for x in all():
		if x.to_lower() == n.to_lower():
			return true
	return false

func create(n: String) -> bool:
	n = clean_name(n)
	if n == "" or _taken(n):
		last_error = "Type a name first." if n == "" else "There's already a pack called %s." % n
		return false
	if not _make_dirs(n):
		last_error = "Couldn't make that folder."
		return false
	var f := FileAccess.open(root.path_join(n).path_join("pack.json"), FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify({"base": base, "slots": []}))
		f.close()
	open(n)
	return true

func rename(n: String) -> bool:
	if is_built_in():
		last_error = "Built-in packs keep their names."
		return false
	n = clean_name(n)
	if n == current:
		return true
	if n == "" or _taken(n):
		last_error = "Type a name first." if n == "" else "There's already a pack called %s." % n
		return false
	if DirAccess.rename_absolute(dir(), root.path_join(n)) != OK:
		last_error = "Couldn't rename it. Close any window that has the folder open."
		return false
	open(n)
	return true

func open(n: String) -> void:
	current = n
	var cfg := ConfigFile.new()
	cfg.load("user://settings.cfg")
	cfg.set_value("packs", "current", n)
	cfg.save("user://settings.cfg")
	reload()

## Reads the folder again, so pictures dropped in with Explorer show up.
func reload() -> void:
	_reload()
	_kept = []
	for t in [Themes.ALL[base], Themes.ALL[Themes.ORDER[0]]]:
		for i in SLOTS:
			_kept.append(load(t.tiles % (i + 1)))
		_kept.append(load(t.bomb))
		if t.has("bomber"):
			_kept.append(load(t.bomber))
	changed.emit()

func _reload() -> void:
	bomb = null
	loaded = ""
	if is_built_in():
		base = current
		slots = []
		slots.resize(SLOTS)
		backgrounds = []
		_seen.clear()
		return
	_make_dirs(current)
	var saved := {}
	var f := FileAccess.open(dir().path_join("pack.json"), FileAccess.READ)
	if f:
		var j = JSON.parse_string(f.get_as_text())
		if j is Dictionary:
			saved = j
	base = str(saved.get("base", Themes.ORDER[0]))
	if base not in Themes.ALL:
		base = Themes.ORDER[0]
	loaded = str(saved.get("loaded", ""))
	for f2 in _pictures_in(dir()):
		if f2.get_basename().to_lower() == "bomb":
			var img := load_image(dir().path_join(f2), 1024)
			if img:
				var side := mini(img.get_width(), img.get_height())
				img = img.get_region(Rect2i((img.get_size() - Vector2i.ONE * side) / 2, Vector2i.ONE * side))
				img.resize(256, 256, Image.INTERPOLATE_LANCZOS)
				img.generate_mipmaps()
				bomb = ImageTexture.create_from_image(img)
	var files := _pictures_in(dir().path_join("tiles"))
	var old = saved.get("slots", [])
	slots = []
	slots.resize(SLOTS)
	for i in SLOTS:
		if old is Array and i < old.size() and old[i] is Dictionary:
			var o: Dictionary = old[i]
			var at := files.find(str(o.get("file", "")))
			if at >= 0:
				slots[i] = _load_slot(files[at], float(o.get("zoom", 1)), float(o.get("x", .5)), float(o.get("y", .5)))
				files.remove_at(at)
	for i in SLOTS:
		while slots[i] == null and not files.is_empty():
			slots[i] = _load_slot(files[0])
			files.remove_at(0)
	backgrounds = _files_in(dir().path_join("background"), EXT + CLIPS)
	_seen.clear()
	save()

func save() -> void:
	if is_built_in():
		return
	var out := []
	for s in slots:
		out.append(null if s == null else {"file": s.file, "zoom": s.zoom, "x": s.x, "y": s.y})
	var f := FileAccess.open(dir().path_join("pack.json"), FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify({"base": base, "slots": out, "loaded": loaded}, "\t"))

	if UI.web():
		_keep()

## Browsers save in the background, and a save that overlaps another change can fail.
## So ask for it again once things have gone quiet.
func _keep() -> void:
	_sync += 1
	var mine := _sync
	for wait in [.5, 2.0, 5.0]:
		await get_tree().create_timer(wait).timeout
		if mine != _sync:
			return
		JavaScriptBridge.force_fs_sync()

func _bytes(path: String) -> PackedByteArray:
	return incoming[path] if path in incoming else FileAccess.get_file_as_bytes(path)

func texture(i: int) -> Texture2D:
	if i >= SLOTS:
		return bomb if bomb and not hidden else load(look().bomb)
	return load(look().tiles % (i + 1)) if shows_default(i) else slots[i].tex

func shows_default(i: int) -> bool:
	return hidden or slots[i] == null

func _own_backgrounds() -> bool:
	return not hidden and not backgrounds.is_empty()

func backdrop_count() -> int:
	return backgrounds.size() if _own_backgrounds() else look().backgrounds.size()

func backdrop_key(i: int) -> String:
	if _own_backgrounds():
		return dir().path_join("background").path_join(backgrounds[i % backgrounds.size()])
	return _built_in_bg(i)[0]

func _built_in_bg(i: int) -> Array:
	return look().backgrounds[i % look().backgrounds.size()]

## Where the subject is, for screens too narrow to show the whole picture.
func backdrop_focus(i: int) -> float:
	return .38 if _own_backgrounds() else _built_in_bg(i)[1] # people in them usually stand left of the middle

## A Texture2D or a VideoStream. Pictures that won't open fall back to a built-in one.
func backdrop(i: int) -> Resource:
	var key := backdrop_key(i)
	if key.begins_with("res://"):
		return load(key)
	if key.get_extension().to_lower() == "ogv":
		var v := VideoStreamTheora.new() # each player needs its own
		v.file = key
		return v
	if key.get_extension().to_lower() == "avi":
		if key not in _seen:
			_seen[key] = MotionClip.open(key)
		return _seen[key] if _seen[key] else load(_built_in_bg(i)[0])
	if key not in _seen:
		var img := load_image(key, 1920 if UI.phone() else 2560)
		if img == null:
			return load(_built_in_bg(i)[0])
		if _seen.size() > 3:
			_seen.clear()
		_seen[key] = ImageTexture.create_from_image(img)
	return _seen[key]

func toggle_hidden() -> void:
	hidden = not hidden
	changed.emit()

func set_slot(i: int, path: String) -> bool:
	_ensure_own()
	var n := _copy_in(path, "tiles")
	if n == "":
		return false
	var s = _load_slot(n)
	if slots[i] != null:
		_retire("tiles", slots[i].file)
	slots[i] = s
	loaded = ""
	save()
	changed.emit()
	return true

## Fills empty tiles first, then replaces from the first tile on. Returns how many worked.
func add_several(paths: PackedStringArray) -> int:
	var order := range(SLOTS).filter(func(i): return slots[i] == null)
	order.append_array(range(SLOTS).filter(func(i): return slots[i] != null))
	var done := 0
	for p in paths:
		if done >= SLOTS:
			break
		if set_slot(order[done], p):
			done += 1
	return done

func remove_slot(i: int) -> void:
	if slots[i] == null:
		return
	_retire("tiles", slots[i].file)
	slots[i] = null
	_changed_by_hand()
	reload()

## Returns how many were added.
func add_backgrounds(paths: PackedStringArray) -> int:
	if paths.is_empty():
		return 0
	_ensure_own()
	var n := 0
	for p in paths:
		if _copy_in(p, "background") != "":
			n += 1
	_changed_by_hand()
	reload()
	return n

## Turns an MP4 (or similar) into a background with FFmpeg, without freezing the game.
func add_movie(path: String) -> bool:
	var tool := _ffmpeg()
	if tool == "":
		last_error = "Videos need FFmpeg. In PowerShell run: winget install Gyan.FFmpeg  Then restart the game."
		return false
	_ensure_own()
	var pack := dir()
	var made := pack.path_join("unused/converting.avi")
	DirAccess.make_dir_recursive_absolute(made.get_base_dir())
	var id := OS.create_process(tool, ["-y", "-loglevel", "error", "-i", path, "-t", "60", "-an",
			"-vf", "scale='min(1920,iw)':-2,fps=24", "-c:v", "mjpeg", "-pix_fmt", "yuvj420p", "-q:v", "4", made])
	while id > 0 and OS.is_process_running(id):
		await get_tree().create_timer(.25, true, false, true).timeout
	if MotionClip.open(made) == null:
		DirAccess.remove_absolute(made)
		last_error = "%s couldn't be converted." % path.get_file()
		return false
	var folder := pack.path_join("background")
	var base := path.get_file().get_basename()
	if FileAccess.file_exists(folder.path_join(base + ".ogv")): # an older, glitchy copy of this clip
		DirAccess.rename_absolute(folder.path_join(base + ".ogv"), pack.path_join("unused").path_join(_free_name(pack.path_join("unused"), base + ".ogv")))
	DirAccess.rename_absolute(made, folder.path_join(_free_name(folder, base + ".avi")))
	if pack == dir(): # the player may have switched packs meanwhile
		_changed_by_hand()
		reload()
	return true

func _ffmpeg() -> String:
	var beside := OS.get_executable_path().get_base_dir().path_join("ffmpeg.exe")
	if FileAccess.file_exists(beside):
		return beside
	return "ffmpeg" if OS.execute("ffmpeg", ["-version"]) == 0 else ""

func remove_background(i: int) -> void:
	if i < backgrounds.size():
		_retire("background", backgrounds[i])
		_changed_by_hand()
	reload()

func _changed_by_hand() -> void:
	loaded = ""
	save()

# ---------------------------------------------------------------- loading a pack from a zip
## The zip can hold one pack or several. Each is a folder with "tiles" and "background" in it
## (just like the ones in "pictures"), or simply a folder of pictures: the first six become
## tiles and the rest backgrounds. Loading a newer zip of the same pack replaces it.
## Returns a line to show the player.
func load_zip(path: String) -> String:
	var where := path
	if path in incoming: # the zip reader needs a real file
		where = "user://loading.zip"
		var f := FileAccess.open(where, FileAccess.WRITE)
		if f == null or not f.store_buffer(incoming[path]):
			return "There isn't enough room to open that pack."
		f.close()
	var zip := ZIPReader.new()
	if zip.open(where) != OK:
		return "%s isn't a zip file, or it's damaged." % path.get_file()
	var zip_name := RegEx.create_from_string("\\s*\\(\\d+\\)$").sub(path.get_file().get_basename(), "") # "Sports (1)" is a second download
	var found := _sort_zip(zip, zip_name)
	var done := PackedStringArray()
	var skipped := 0
	for n in found:
		var got := _load_pack(zip, n, found[n])
		skipped += got.skipped
		if got.text != "":
			done.append(got.text)
	zip.close()
	if where != path:
		DirAccess.remove_absolute(where)
	if done.is_empty():
		return "No pictures found in %s. It needs JPG, PNG or WebP pictures." % path.get_file()
	return "%s.%s" % [". ".join(done), " %d %s skipped." % [skipped, "file" if skipped == 1 else "files"] if skipped else ""]

## Works out which pack each file in the zip belongs to: name -> {tiles, background, bomb, info, skipped}
func _sort_zip(zip: ZIPReader, zip_name: String) -> Dictionary:
	var out := {}
	var loose := {}
	var files := Array(zip.get_files())
	files.sort_custom(func(a, b): return a.naturalnocasecmp_to(b) < 0)
	for f in files:
		var clean: String = f.replace("\\", "/")
		var parts := clean.split("/")
		var file := parts[-1]
		if file == "" or file.begins_with(".") or "__MACOSX" in parts or "unused" in parts:
			continue
		parts.resize(parts.size() - 1)
		var sub := ""
		if parts.size() > 0 and parts[-1].to_lower() in ["tiles", "tile", "background", "backgrounds"]:
			sub = "tiles" if parts[-1].to_lower().begins_with("tile") else "background"
			parts.resize(parts.size() - 1)
		var n := clean_name(parts[-1] if parts.size() > 0 else zip_name)
		if n == "":
			n = "Loaded pack"
		if n not in out:
			out[n] = {"tiles": [], "background": [], "bomb": "", "info": "", "skipped": 0}
			loose[n] = []
		var kind := file.get_extension().to_lower()
		var stem := file.get_basename().to_lower()
		if file.to_lower() == "pack.json":
			out[n].info = f
		elif kind in CLIPS and not UI.web() and not UI.phone():
			out[n].background.append(f)
		elif kind not in EXT:
			if kind in CLIPS + MOVIES + ["heic", "heif", "avif", "tif", "tiff"]:
				out[n].skipped += 1
		elif sub != "":
			out[n][sub].append(f)
		elif stem == "bomb":
			out[n].bomb = f
		elif stem.begins_with("tile"):
			out[n].tiles.append(f)
		elif stem.begins_with("bg") or stem.begins_with("back"):
			out[n].background.append(f)
		else:
			loose[n].append(f)
	for n in out:
		for f in loose[n]:
			out[n]["tiles" if out[n].tiles.size() < SLOTS else "background"].append(f)
	return out

func _load_pack(zip: ZIPReader, n: String, from: Dictionary) -> Dictionary:
	var skipped: int = from.skipped
	var good := [] # check everything opens before touching a pack that's already here
	var count := {"tiles": 0, "background": 0, "": 0}
	for sub in ["tiles", "background", ""]:
		for f in (from[sub] if sub != "" else ([from.bomb] if from.bomb != "" else [])):
			var b := zip.read_file(f)
			if f.get_extension().to_lower() not in CLIPS:
				b = _slim(b)
			if b.is_empty():
				skipped += 1
				continue
			good.append([sub, f.replace("\\", "/").get_file().validate_filename() if sub != "" else "bomb." + f.get_extension().to_lower(), b])
			count[sub] += 1
	if good.is_empty():
		return {"text": "", "skipped": skipped}
	if n in Themes.ALL:
		n = "My " + n
	var source := n
	var update := false
	for mine in list():
		var file := root.path_join(mine).path_join("pack.json")
		var j = JSON.parse_string(FileAccess.get_file_as_string(file)) if FileAccess.file_exists(file) else null
		if j is Dictionary and str(j.get("loaded", "")) == source:
			update = true
			n = mine
			break
	if not update: # never write over a pack made by hand
		var plain := n
		var i := 2
		while _taken(n):
			n = "%s %d" % [plain, i]
			i += 1
	current = n
	_make_dirs(n)
	if update:
		for sub in ["tiles", "background", ""]:
			for f in _files_in(dir().path_join(sub), EXT + CLIPS):
				if UI.web(): # nobody can get at the "unused" folder there, so don't fill the phone up
					DirAccess.remove_absolute(dir().path_join(sub).path_join(f))
				else:
					_retire(sub, f)
	var full := false
	for g in good:
		var d: String = dir().path_join(g[0])
		var out := FileAccess.open(d.path_join(_free_name(d, g[1])), FileAccess.WRITE)
		if out == null or not out.store_buffer(g[2]):
			full = true
	var info = JSON.parse_string(zip.read_file(from.info).get_string_from_utf8()) if from.info != "" else null
	var keep := {"base": Themes.ORDER[0], "slots": [], "loaded": source}
	if info is Dictionary:
		for k in ["base", "slots"]:
			keep[k] = info.get(k, keep[k])
	var p := FileAccess.open(dir().path_join("pack.json"), FileAccess.WRITE)
	if p:
		p.store_string(JSON.stringify(keep))
		p.close()
	open(n)
	if full:
		return {"text": "Ran out of room, so %s is missing some pictures" % n, "skipped": skipped}
	return {"text": "%s %s: %d %s and %d %s" % [n, "updated" if update else "loaded", count.tiles, "tile" if count.tiles == 1 else "tiles",
			count.background, "background" if count.background == 1 else "backgrounds"], "skipped": skipped}

## Checks a picture opens. On a phone or the web, big ones are shrunk so packs don't fill the storage.
func _slim(b: PackedByteArray) -> PackedByteArray:
	incoming["slim"] = b
	var small := UI.web() or UI.phone()
	var img := load_image("slim", 1600 if small else 16384)
	incoming.erase("slim")
	if img == null:
		return PackedByteArray()
	return img.save_jpg_to_buffer(.9) if small and b.size() > 700000 else b

func set_crop(i: int, zoom: float, x: float, y: float, final := true) -> void:
	var s = slots[i]
	s.zoom = clampf(zoom, 1.0, 5.0)
	var r := _crop(s, x, y)
	var size := Vector2(s.img.get_size())
	s.x = (r.position.x + r.size.x / 2.0) / size.x
	s.y = (r.position.y + r.size.y / 2.0) / size.y
	if final:
		_render(s)
		save()
		changed.emit()

## The square part of the picture that shows on the tile, in picture pixels.
func crop_rect(i: int) -> Rect2:
	return _crop(slots[i], slots[i].x, slots[i].y)

func _crop(s: Dictionary, x: float, y: float) -> Rect2:
	var size := Vector2(s.img.get_size())
	var side: float = minf(size.x, size.y) / s.zoom
	var pos := (Vector2(x, y) * size - Vector2.ONE * side / 2.0).clamp(Vector2.ZERO, size - Vector2.ONE * side)
	return Rect2(pos, Vector2.ONE * side)

func _load_slot(file: String, zoom := 1.0, x := .5, y := -1.0):
	var img := load_image(dir().path_join("tiles").path_join(file), 1024 if UI.phone() else 1400)
	if img == null:
		return null
	if y < 0: # tall photos usually have the face above the middle
		y = .4 if img.get_height() > img.get_width() else .5
	var s := {"file": file, "zoom": clampf(zoom, 1, 5), "x": x, "y": y, "img": img,
			"full": ImageTexture.create_from_image(img), "tex": null}
	_render(s)
	return s

func _render(s: Dictionary) -> void:
	var r := Rect2i(_crop(s, s.x, s.y))
	r.size = r.size.max(Vector2i.ONE)
	var img: Image = s.img.get_region(r)
	img.resize(256, 256, Image.INTERPOLATE_LANCZOS if r.size.x > 256 else Image.INTERPOLATE_CUBIC)
	img.generate_mipmaps()
	s.tex = ImageTexture.create_from_image(img)

func _pictures_in(d: String) -> Array:
	return _files_in(d, EXT)

func _files_in(d: String, kinds: Array) -> Array:
	var out := []
	for f in DirAccess.get_files_at(d):
		if f.get_extension().to_lower() in kinds:
			out.append(f)
	out.sort_custom(func(a, b): return a.naturalnocasecmp_to(b) < 0)
	return out

func _free_name(d: String, n: String) -> String:
	var base := n.get_basename()
	var ext := n.get_extension()
	var i := 2
	while FileAccess.file_exists(d.path_join(n)):
		n = "%s (%d).%s" % [base, i, ext]
		i += 1
	return n

func _copy_in(path: String, sub: String) -> String:
	var bytes := _bytes(path)
	if bytes.is_empty():
		last_error = "Couldn't read %s. Check the game is allowed to see your photos." % path.get_file()
		return ""
	var video := sub == "background" and path.get_extension().to_lower() in CLIPS
	if not video and load_image(path, 64) == null:
		last_error = "%s won't open. Use a JPG, PNG or WebP picture." % path.get_file()
		return ""
	var n := path.get_file().validate_filename()
	if not video and n.get_extension().to_lower() not in EXT: # some phone apps leave the extension off
		n += ".jpg"
	var d := dir().path_join(sub)
	n = _free_name(d, n)
	var f := FileAccess.open(d.path_join(n), FileAccess.WRITE)
	if f == null or not f.store_buffer(bytes):
		last_error = "Couldn't copy %s into the pack." % path.get_file()
		return ""
	return n

func _retire(sub: String, file: String) -> void:
	var d := dir().path_join("unused")
	DirAccess.make_dir_recursive_absolute(d)
	DirAccess.rename_absolute(dir().path_join(sub).path_join(file), d.path_join(_free_name(d, file)))

## Loads by what the file really is, not its extension, and turns phone photos upright.
func load_image(path: String, max_side: int) -> Image:
	var b := _bytes(path)
	if b.size() < 16:
		return null
	var img := Image.new()
	var err := ERR_FILE_UNRECOGNIZED
	if b[0] == 0xFF and b[1] == 0xD8:
		err = img.load_jpg_from_buffer(b)
	elif b[0] == 0x89 and b[1] == 0x50:
		err = img.load_png_from_buffer(b)
	elif b[0] == 0x52 and b[1] == 0x49 and b[8] == 0x57:
		err = img.load_webp_from_buffer(b)
	elif b[0] == 0x42 and b[1] == 0x4D:
		err = img.load_bmp_from_buffer(b)
	if err != OK or img.is_empty():
		return null
	var big := maxi(img.get_width(), img.get_height())
	if big > max_side:
		var k := float(max_side) / big
		img.resize(maxi(1, int(img.get_width() * k)), maxi(1, int(img.get_height() * k)), Image.INTERPOLATE_LANCZOS)
	if b[0] == 0xFF:
		match _exif_turn(b):
			2: img.flip_x()
			3: img.rotate_180()
			4: img.flip_y()
			5:
				img.rotate_90(CLOCKWISE)
				img.flip_x()
			6: img.rotate_90(CLOCKWISE)
			7:
				img.rotate_90(COUNTERCLOCKWISE)
				img.flip_x()
			8: img.rotate_90(COUNTERCLOCKWISE)
	return img

func _exif_turn(b: PackedByteArray) -> int:
	var i := 2
	while i + 10 < b.size() and b[i] == 0xFF and b[i + 1] != 0xDA:
		var length := (b[i + 2] << 8) | b[i + 3]
		if b[i + 1] == 0xE1 and b[i + 4] == 0x45 and b[i + 5] == 0x78 and b[i + 6] == 0x69 and b[i + 7] == 0x66:
			var t := i + 10
			if t + 8 > b.size():
				return 1
			var little := b[t] == 0x49
			var u16 := func(o: int) -> int:
				if o + 1 >= b.size():
					return 0
				return b[o] | (b[o + 1] << 8) if little else (b[o] << 8) | b[o + 1]
			var ifd: int = t + (u16.call(t + 4) | (u16.call(t + 6) << 16) if little else (u16.call(t + 4) << 16) | u16.call(t + 6))
			for k in mini(u16.call(ifd), 200):
				var e := ifd + 2 + k * 12
				if u16.call(e) == 0x0112:
					return u16.call(e + 8)
			return 1
		i += 2 + maxi(length, 2)
	return 1
