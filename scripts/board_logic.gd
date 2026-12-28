class_name BoardLogic
extends RefCounted
## The rules, with no graphics. grid[row][col] holds a tile type 0 to 5, or -1 when empty.
const N := 8
const TYPES := 6
var grid: Array = []

func fill() -> void:
	while true:
		grid = []
		for r in N:
			var row := []
			row.resize(N)
			grid.append(row)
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

## Every cell that is part of a line of 3 or more.
func matches() -> Array[Vector2i]:
	var hit := {}
	for i in N:
		for horizontal in [true, false]:
			var start := 0
			for j in range(1, N + 1):
				var same := false
				if j < N:
					var a: int = grid[i][j] if horizontal else grid[j][i]
					var b: int = grid[i][start] if horizontal else grid[start][i]
					same = a == b and a >= 0
				if not same:
					if j - start >= 3:
						for k in range(start, j):
							hit[Vector2i(k, i) if horizontal else Vector2i(i, k)] = true
					start = j
	var out: Array[Vector2i] = []
	out.assign(hit.keys())
	return out

func _lines_at(p: Vector2i) -> bool:
	var t: int = grid[p.y][p.x]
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

func clear(cells: Array[Vector2i]) -> void:
	for p in cells:
		grid[p.y][p.x] = -1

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
					falls.append([c, r, w])
				w -= 1
		var missing := w + 1
		for r in range(w, -1, -1):
			grid[r][c] = randi() % TYPES
			falls.append([c, r - missing, r])
	return falls

func shuffle() -> void:
	var all := []
	for r in N:
		all.append_array(grid[r])
	for attempt in 500:
		all.shuffle()
		for i in N * N:
			grid[i / N][i % N] = all[i]
		if matches().is_empty() and not find_move().is_empty():
			return
	fill()
