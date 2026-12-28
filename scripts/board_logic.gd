class_name BoardLogic
extends RefCounted
## The rules, with no graphics. grid[row][col] holds a tile type 0 to 5, or -1 when empty.
const N := 8
const TYPES := 6
const BOMB_TYPE := 6                     # the bomb has no picture of its own, so it never lines up
enum { PLAIN, ROW, COLUMN, BLAST, BOMB } # what a tile does when it goes off
var grid: Array = []
var spec: Array = []                     # same shape as grid, holds one of the above

func fill() -> void:
	while true:
		grid = []
		spec = []
		for r in N:
			var row := []
			row.resize(N)
			grid.append(row)
			var plain := []
			plain.resize(N)
			plain.fill(PLAIN)
			spec.append(plain)
			for c in N:
				var t := randi() % TYPES
				while (c > 1 and row[c - 1] == t and row[c - 2] == t) \
						or (r > 1 and grid[r - 1][c] == t and grid[r - 2][c] == t):
					t = randi() % TYPES
				row[c] = t
		if not find_move().is_empty():
			return

func swap(a: Vector2i, b: Vector2i) -> void:
	var t = grid[a.y][a.x]
	grid[a.y][a.x] = grid[b.y][b.x]
	grid[b.y][b.x] = t
	t = spec[a.y][a.x]
	spec[a.y][a.x] = spec[b.y][b.x]
	spec[b.y][b.x] = t

## Every line of 3 or more: [cells, is_horizontal].
func runs() -> Array:
	var out := []
	for i in N:
		for horizontal in [true, false]:
			var start := 0
			for j in range(1, N + 1):
				var same := false
				if j < N:
					var a: int = grid[i][j] if horizontal else grid[j][i]
					var b: int = grid[i][start] if horizontal else grid[start][i]
					same = a == b and a >= 0 and a < BOMB_TYPE
				if not same:
					if j - start >= 3:
						var cells := []
						for k in range(start, j):
							cells.append(Vector2i(k, i) if horizontal else Vector2i(i, k))
						out.append([cells, horizontal])
					start = j
	return out

func matches() -> Array[Vector2i]:
	var hit := {}
	for run in runs():
		for p in run[0]:
			hit[p] = true
	var out: Array[Vector2i] = []
	out.assign(hit.keys())
	return out

func is_combo(a: Vector2i, b: Vector2i) -> bool:
	var ka: int = spec[a.y][a.x]
	var kb: int = spec[b.y][b.x]
	return ka == BOMB or kb == BOMB or (ka > 0 and kb > 0)

## Works out one round of clearing. Returns {} when nothing lines up, otherwise:
##   delay: cell -> seconds until it breaks
##   make:  [{at, kind, type, from}] specials earned, and the tiles that merge into them
##   fx:    [{kind, at, to, wait}] things to draw
##   turn:  [{at, kind}] tiles that become specials first (a bomb swapped with a special)
func step(pivots: Array) -> Dictionary:
	var found := runs()
	if found.is_empty():
		return {}
	var make := []
	var used := {}
	found.sort_custom(func(x, y): return x[0].size() > y[0].size())
	for run in found: # 5 in a line
		if run[0].size() >= 5:
			_earn(make, used, run[0], _pivot(run[0], pivots), BOMB)
	for h in found: # L and T shapes
		for v in found:
			if h[1] and not v[1]:
				for p in h[0]:
					if p in v[0] and not _any_used(used, h[0] + v[0]):
						_earn(make, used, h[0] + v[0], p, BLAST)
	for run in found: # 4 in a line
		if run[0].size() == 4 and not _any_used(used, run[0]):
			_earn(make, used, run[0], _pivot(run[0], pivots), ROW if run[1] else COLUMN)
	var seeds := {}
	for p in matches():
		seeds[p] = 0.0
	return _blow(seeds, [], make)

func _pivot(cells: Array, pivots: Array) -> Vector2i:
	for p in pivots:
		if p in cells:
			return p
	return cells[cells.size() / 2]

func _any_used(used: Dictionary, cells: Array) -> bool:
	return cells.any(func(p): return p in used)

func _earn(make: Array, used: Dictionary, cells: Array, at: Vector2i, kind: int) -> void:
	for p in cells:
		used[p] = true
	make.append({"at": at, "kind": kind, "type": BOMB_TYPE if kind == BOMB else grid[at.y][at.x], "from": cells})

## Two specials, or a bomb and anything, swapped into each other. Call after swap(a, b).
func combo(a: Vector2i, b: Vector2i) -> Dictionary:
	var ka: int = spec[a.y][a.x]
	var kb: int = spec[b.y][b.x]
	var fx := []
	var seeds := {a: 0.0, b: 0.0}
	if ka == BOMB and kb == BOMB:
		for r in N:
			for c in N:
				var p := Vector2i(c, r)
				seeds[p] = .35 + Vector2(p - b).length() * .07
				spec[r][c] = PLAIN
		fx.append({"kind": "nova", "at": b, "to": b, "wait": .1})
		return _blow(seeds, fx, [])
	if ka == BOMB or kb == BOMB:
		var bomb := a if ka == BOMB else b
		var other := b if ka == BOMB else a
		var kind: int = spec[other.y][other.x]
		var type: int = grid[other.y][other.x]
		spec[bomb.y][bomb.x] = PLAIN
		var turn := []
		var i := 0
		for p in cells_of(type):
			seeds[p] = .12 + i * .035
			fx.append({"kind": "zap", "at": bomb, "to": p, "wait": i * .035})
			i += 1
			if kind > 0 and spec[p.y][p.x] == PLAIN:
				spec[p.y][p.x] = [ROW, COLUMN].pick_random() if kind != BLAST else BLAST
				turn.append({"at": p, "kind": spec[p.y][p.x]})
		var out := _blow(seeds, fx, [])
		out.turn = turn
		return out
	spec[a.y][a.x] = PLAIN
	spec[b.y][b.x] = PLAIN
	var reach := 0
	if ka == BLAST and kb == BLAST:
		fx.append({"kind": "big", "at": b, "to": b, "wait": 0.0})
		for p in area(BLAST, b, 2):
			seeds[p] = .05 + Vector2(p - b).length() * .05
		return _blow(seeds, fx, [])
	if ka == BLAST or kb == BLAST:
		reach = 1 # a blaster and a blast tile: three rows and three columns
	for d in range(-reach, reach + 1):
		for kind in [ROW, COLUMN]:
			var from := b + (Vector2i(0, d) if kind == ROW else Vector2i(d, 0))
			if inside(from):
				fx.append({"kind": "row" if kind == ROW else "column", "at": from, "to": from, "wait": absi(d) * .08})
				for p in area(kind, from):
					seeds[p] = minf(seeds.get(p, 9.0), absi(d) * .08 + Vector2(p - from).length() * .035)
	return _blow(seeds, fx, [])

func cells_of(type: int) -> Array:
	var out := []
	for r in N:
		for c in N:
			if grid[r][c] == type:
				out.append(Vector2i(c, r))
	return out

func area(kind: int, at: Vector2i, reach := 1) -> Array:
	var out := []
	for r in N:
		for c in N:
			if (kind == ROW and r == at.y) or (kind == COLUMN and c == at.x) \
					or (kind == BLAST and absi(c - at.x) <= reach and absi(r - at.y) <= reach):
				out.append(Vector2i(c, r))
	return out

## Spreads outward: any special that gets hit goes off too.
func _blow(seeds: Dictionary, fx: Array, make: Array) -> Dictionary:
	var delay := {}
	for p in seeds:
		if grid[p.y][p.x] >= 0:
			delay[p] = seeds[p]
	var queue := delay.keys()
	while not queue.is_empty():
		var p: Vector2i = queue.pop_front()
		var kind: int = spec[p.y][p.x]
		if kind == PLAIN:
			continue
		spec[p.y][p.x] = PLAIN
		var hit := []
		if kind == BOMB: # set off by something else: takes out the most common picture
			var most := []
			for t in TYPES:
				var all := cells_of(t)
				if all.size() > most.size():
					most = all
			hit = most
			for q in hit:
				fx.append({"kind": "zap", "at": p, "to": q, "wait": delay[p]})
		else:
			hit = area(kind, p)
			fx.append({"kind": ["", "row", "column", "blast"][kind], "at": p, "to": p, "wait": delay[p]})
		for q in hit:
			if q not in delay and grid[q.y][q.x] >= 0:
				delay[q] = delay[p] + .05 + Vector2(q - p).length() * .035
				queue.append(q)
	return {"delay": delay, "make": make, "fx": fx, "turn": []}

## Applies a round: clears the cells and puts the new specials in.
func apply(s: Dictionary) -> void:
	clear(s.delay.keys())
	for m in s.make:
		grid[m.at.y][m.at.x] = m.type
		spec[m.at.y][m.at.x] = m.kind

func _lines_at(p: Vector2i) -> bool:
	var t: int = grid[p.y][p.x]
	if t < 0 or t >= BOMB_TYPE:
		return false
	for d in [Vector2i.RIGHT, Vector2i.DOWN]:
		var n := 1
		for s in [1, -1]:
			var q: Vector2i = p + d * s
			while inside(q) and grid[q.y][q.x] == t:
				n += 1
				q += d * s
		if n >= 3:
			return true
	return false

func inside(p: Vector2i) -> bool:
	return p.x >= 0 and p.y >= 0 and p.x < N and p.y < N

func swap_works(a: Vector2i, b: Vector2i) -> bool:
	if is_combo(a, b):
		return true
	swap(a, b)
	var ok := _lines_at(a) or _lines_at(b)
	swap(a, b)
	return ok

func all_moves() -> Array:
	var out := []
	for r in N:
		for c in N:
			for d in [Vector2i.RIGHT, Vector2i.DOWN]:
				var a := Vector2i(c, r)
				var b: Vector2i = a + d
				if inside(b) and swap_works(a, b):
					out.append([a, b])
	return out

func find_move() -> Array:
	var m := all_moves()
	return [] if m.is_empty() else m.pick_random()

func clear(cells: Array) -> void:
	for p in cells:
		grid[p.y][p.x] = -1
		spec[p.y][p.x] = PLAIN

## Drops tiles into the gaps and adds new ones.
## Returns [column, from_row, to_row]; from_row is negative for new tiles.
func collapse() -> Array:
	var falls := []
	for c in N:
		var w := N - 1
		for r in range(N - 1, -1, -1):
			if grid[r][c] >= 0:
				if w != r:
					grid[w][c] = grid[r][c]
					grid[r][c] = -1
					spec[w][c] = spec[r][c]
					spec[r][c] = PLAIN
					falls.append([c, r, w])
				w -= 1
		var missing := w + 1
		for r in range(w, -1, -1):
			grid[r][c] = randi() % TYPES
			spec[r][c] = PLAIN
			falls.append([c, r - missing, r])
	return falls

func shuffle() -> void:
	var all := []
	for r in N:
		for c in N:
			all.append([grid[r][c], spec[r][c]])
	for attempt in 500:
		all.shuffle()
		for i in N * N:
			grid[i / N][i % N] = all[i][0]
			spec[i / N][i % N] = all[i][1]
		if matches().is_empty() and not find_move().is_empty():
			return
	fill()
