class_name Scores
## Top 10 for each mode, kept on this device only.
const PATH := "user://scores.json"
const KEEP := 10
static var _data := {}

static func _load() -> void:
	if not _data.is_empty():
		return
	var j = JSON.parse_string(FileAccess.get_file_as_string(PATH)) if FileAccess.file_exists(PATH) else null
	_data = j if j is Dictionary else {}
	if not _data.get("boards") is Dictionary:
		_data.boards = {}
	_data.name = str(_data.get("name", ""))

static func _save() -> void:
	var f := FileAccess.open(PATH, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(_data))

static func rows(mode: String) -> Array:
	_load()
	var b = _data.boards.get(mode)
	return b if b is Array else []

static func player() -> String:
	_load()
	return _data.name

static func set_player(n: String) -> void:
	_load()
	n = n.strip_edges().left(12)
	if n == "":
		return
	for m in _data.boards: # scores made before there was a name
		for row in _data.boards[m]:
			if row.name == "":
				row.name = n
	_data.name = n
	_save()

## Adds a score, or improves the one already there for the same run.
## Returns its place from 1 to 10, or 0 if it didn't make the list.
static func add(mode: String, score: int, level: int, run: String) -> int:
	_load()
	if score <= 0:
		return 0
	var list := rows(mode).duplicate()
	var row := {"name": _data.name, "score": score, "level": level, "run": run}
	for r in list:
		if r.run == run:
			if r.score >= score:
				return list.find(r) + 1
			row.name = r.name
			list.erase(r)
			break
	list.append(row)
	list.sort_custom(func(a, b): return a.score > b.score)
	list = list.slice(0, KEEP)
	_data.boards[mode] = list
	_save()
	return list.find(row) + 1

static func commas(n: int) -> String:
	var s := str(absi(n))
	var out := ""
	while s.length() > 3:
		out = "," + s.right(3) + out
		s = s.left(-3)
	return ("-" if n < 0 else "") + s + out
