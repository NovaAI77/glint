class_name Board
extends Node2D
## Draws the board, handles the mouse and plays out each move.
signal scored(points: int, chain: int)
signal move_used
signal bonus(made: int, chain: int)
signal settled
signal message(text: String)

const N := BoardLogic.N
const CELL := 98.0
const SIZE := CELL * N
const RECORD := 3 # tile type of the built-in record
const RIMS := [Color("ff2e88"), Color("ffc93c"), Color("37d6ff"), Color("9a63ff"), Color("35e08a"), Color("ff7a3c"), Color("ffe9b8")]

var logic := BoardLogic.new()
var tiles: Array = []
var busy := true
var active := true
var chosen := Vector2i(-1, -1)
var _press := Vector2i(-1, -1)
var _press_at := Vector2.ZERO
var _idle := 0.0
var _hop := 5.0
var _wins := 0
var _hint: Array = []
## Reveal mode: how many times each spot still needs clearing. Empty in the other modes.
var cover: Array = []
const NEARLY := 12 # with this few spots left, every match throws a spark at one more
var peek := Backdrop.new() # the picture under the tiles
var _lid := Node2D.new()   # what hides it
var _frames := Node2D.new() # marks spots that need clearing twice
var _mats: Array = []
var _layer := Node2D.new()
var _clip := Control.new() # new tiles fall in from behind the top edge
var _fx := Node2D.new()
var _ring := Node2D.new()
var _spark_tex: Texture2D
var _ripple := ColorRect.new()
var _lift := {}      # Reveal: spots whose cover is fading away
var _jolt := 0.0     # how hard the board is shaking
var _jolt_t := 0.0
var _add := CanvasItemMaterial.new()

func _ready() -> void:
	var sh := load("res://shaders/tile.gdshader")
	for c in RIMS:
		var m := ShaderMaterial.new()
		m.shader = sh
		m.set_shader_parameter("rim", c)
		_mats.append(m)
	for m in _mats:
		m.set_shader_parameter("taps", 7 if UI.phone() else 13)
	_add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_clip.clip_contents = true
	_clip.position = Vector2(-8, -8)
	_clip.size = Vector2.ONE * (SIZE + 16)
	_clip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	peek.size = Vector2.ONE * SIZE
	peek.dim = 1.0
	peek.alpha = 0.0
	add_child(peek)
	add_child(_lid)
	_lid.draw.connect(_draw_lid)
	add_child(_clip)
	_layer.position = Vector2(8, 8)
	_clip.add_child(_layer)
	add_child(_frames)
	_frames.draw.connect(_draw_frames)
	add_child(_ring)
	add_child(_fx)
	_ring.draw.connect(_draw_ring)
	_ripple.size = Vector2.ONE * SIZE
	_ripple.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ripple.z_index = 7
	_ripple.material = ShaderMaterial.new()
	_ripple.material.shader = load("res://shaders/ripple.gdshader")
	_ripple.material.set_shader_parameter("size", SIZE)
	_ripple.hide()
	add_child(_ripple)
	_warm_up.call_deferred()
	Packs.changed.connect(refresh)
	refresh()

func refresh() -> void:
	_mats[RECORD].set_shader_parameter("record", _record_showing())
	for row in tiles:
		for t in row:
			if t:
				t.queue_redraw()

## Draws every effect once, too small to see, so the first real one doesn't stutter.
func _warm_up() -> void:
	var made := []
	for n in ["pop", "beam", "wave", "mark", "word"]:
		var s := Sprite2D.new()
		s.texture = Fx.white()
		s.material = ShaderMaterial.new()
		s.material.shader = load("res://shaders/%s.gdshader" % n)
		s.scale = Vector2.ONE * .1
		s.top_level = true
		get_parent().add_child(s)
		made.append(s)
	await get_tree().create_timer(.3).timeout
	for s in made:
		s.queue_free()

func _draw() -> void:
	draw_style_box(_box(Color(.045, .008, .028, .86), Color("ffc93c", .55), 26), Rect2(-18, -18, SIZE + 36, SIZE + 36))
	for r in N:
		for c in N:
			if (r + c) % 2 == 0:
				draw_rect(Rect2(c * CELL, r * CELL, CELL, CELL), Color(1, .3, .55, .05))

func _box(bg: Color, line: Color, r: int) -> StyleBoxFlat:
	var b := StyleBoxFlat.new()
	b.bg_color = bg
	b.border_color = line
	b.set_border_width_all(2)
	b.set_corner_radius_all(r)
	b.shadow_color = Color(1, .1, .42, .22)
	b.shadow_size = 26
	return b

func pos_of(p: Vector2i) -> Vector2:
	return (Vector2(p) + Vector2(.5, .5)) * CELL

func start() -> void:
	busy = true
	choose(Vector2i(-1, -1))
	_unhint()
	for n in _layer.get_children():
		n.queue_free()
	Engine.time_scale = 1
	_clip.clip_contents = true
	self_modulate.a = 1
	_lid.modulate.a = 1
	_lid.queue_redraw()
	_frames.queue_redraw()
	logic.fill()
	tiles = []
	for r in N:
		var row := []
		for c in N:
			var t := _new_tile(logic.grid[r][c])
			t.position = pos_of(Vector2i(c, r - N - 1))
			row.append(t)
		tiles.append(row)
	var tw := create_tween().set_parallel()
	for r in N:
		for c in N:
			_fall(tw, tiles[r][c], pos_of(Vector2i(c, r)), .5, (N - 1 - r) * .045 + c * .02)
	await tw.finished
	Sfx.play("land")
	busy = false
	_idle = 0

## The level is won: every tile lets go and tumbles off the screen.
func fall_away() -> void:
	busy = true
	choose(Vector2i(-1, -1))
	_unhint()
	_clip.clip_contents = false
	var drop := get_viewport_rect().size.y / scale.y + CELL * 2
	var all := []
	for row in tiles:
		all.append_array(row)
	tiles = []
	var tw := create_tween().set_parallel()
	tw.tween_property(self, "self_modulate:a", 0.0, .7).set_delay(.5)
	tw.tween_property(peek, "alpha", 0.0, .8).set_delay(.6)
	var mid := Vector2.ONE * SIZE / 2
	var style := _wins % 3 # tumble, burst, swirl, then round again
	_wins += 1
	for t in all:
		var at: Vector2 = t.position
		var out: Vector2 = at - mid
		var side := randf_range(-1, 1)
		var wait := 0.0
		if style == 0:
			var row_from_bottom: float = N - 1 - floorf(at.y / CELL)
			var time := randf_range(.85, 1.15)
			wait = row_from_bottom * .085 + randf() * .22
			t.z_index = int(row_from_bottom)
			tw.tween_property(t, "rotation", side * .12, .12).set_delay(maxf(0, wait - .12))
			tw.tween_property(t, "position:y", at.y + drop, time).set_delay(wait).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
			tw.tween_property(t, "position:x", at.x + side * 170, time).set_delay(wait)
			tw.tween_property(t, "rotation", side * randf_range(1.5, 4.0), time).set_delay(wait)
		elif style == 1: # everything draws in, then bursts out and drops
			wait = .42 + randf() * .06
			tw.tween_property(t, "position", mid + out * .8, .4).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
			var up := randf_range(120, 420)
			tw.tween_property(t, "position:x", at.x + out.x * randf_range(1.2, 2.4) + side * 120, 1.25).set_delay(wait).set_ease(Tween.EASE_OUT)
			tw.tween_property(t, "position:y", at.y + out.y * .4 - up, .42).set_delay(wait).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
			tw.tween_property(t, "position:y", at.y + drop, .85).set_delay(wait + .42).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
			tw.tween_property(t, "rotation", side * 7, 1.27).set_delay(wait)
		else: # a whirlpool
			wait = (1 - out.length() / (SIZE * .75)) * .35
			tw.tween_method(func(k: float):
				t.position = mid + out.rotated(k * k * 5.5) * (1 - k * k * k)
				t.rotation = k * k * 6
				t.scale = Vector2.ONE * (1 - .85 * k * k), 0.0, 1.0, 1.3).set_delay(wait)
			tw.tween_property(t, "modulate:a", 0.0, .15).set_delay(wait + 1.18)
		if randf() < .3:
			tw.tween_callback(_burst.bind(at, RIMS[t.type])).set_delay(wait)
	tw.tween_callback(_confetti).set_delay(1.3 if style == 2 else .5)
	if style:
		tw.tween_callback(Sfx.play.bind("boom")).set_delay(.42 if style == 1 else 1.4)
	await tw.finished
	for t in all:
		t.queue_free()

func _confetti() -> void:
	var p := Confetti.new()
	p.tones = [RIMS[0], RIMS[1], Color("fff0c2"), RIMS[3], RIMS[2]]
	add_child(p)

func _new_tile(type: int) -> Tile:
	var t := Tile.new()
	t.setup(type, _mats[type])
	_layer.add_child(t)
	return t

func _fall(tw: Tween, t: Node2D, to: Vector2, time: float, wait := 0.0) -> void:
	tw.tween_property(t, "position", to, time).set_delay(wait).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_property(t, "scale", Vector2(1.045, .945), .05).set_delay(wait + time).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tw.tween_property(t, "scale", Vector2.ONE, .2).set_delay(wait + time + .05).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)

# ---------------------------------------------------------------- mouse
func _unhandled_input(e: InputEvent) -> void:
	if busy or not active:
		return
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		var at: Vector2 = make_input_local(e).position
		var p := Vector2i((at / CELL).floor())
		if e.pressed:
			if not logic.inside(p):
				choose(Vector2i(-1, -1))
				return
			_unhint()
			if chosen.x >= 0 and _next_to(chosen, p):
				var a := chosen
				choose(Vector2i(-1, -1))
				try_swap(a, p)
				return
			_press = p
			_press_at = at
			if p == chosen:
				choose(Vector2i(-1, -1))
			else:
				choose(p)
				Sfx.play("select")
		else:
			_press = Vector2i(-1, -1)
	elif e is InputEventMouseMotion and _press.x >= 0:
		var d: Vector2 = make_input_local(e).position - _press_at
		if d.length() > CELL * .35:
			var step := Vector2i(int(signf(d.x)), 0) if absf(d.x) > absf(d.y) else Vector2i(0, int(signf(d.y)))
			var a := _press
			_press = Vector2i(-1, -1)
			choose(Vector2i(-1, -1))
			if logic.inside(a + step):
				try_swap(a, a + step)

func _next_to(a: Vector2i, b: Vector2i) -> bool:
	return absi(a.x - b.x) + absi(a.y - b.y) == 1

func choose(p: Vector2i) -> void:
	if chosen.x >= 0 and tiles.size() == N and tiles[chosen.y][chosen.x]:
		create_tween().tween_property(tiles[chosen.y][chosen.x], "scale", Vector2.ONE, .1)
	chosen = p
	if p.x >= 0:
		create_tween().tween_property(tiles[p.y][p.x], "scale", Vector2.ONE * 1.08, .1)

func _process(dt: float) -> void:
	_ring.queue_redraw()
	_sway(dt)
	_bend_light()
	if busy or not active or chosen.x >= 0:
		_idle = 0
		return
	_idle += dt
	_hop -= dt
	if _hop <= 0:
		_hop = randf_range(8, 14)
		_spin_a_record()
	if _idle > 7 and _hint.is_empty():
		_hint = _best_move() if not cover.is_empty() else logic.find_move()

func _record_showing() -> bool:
	return Packs.look().record and Packs.shows_default(RECORD)

## The only thing tiles do by themselves: once in a while, one record spins.
func _spin_a_record() -> void:
	if not _record_showing():
		return
	var all := logic.cells_of(RECORD)
	if all.is_empty():
		return
	var p: Vector2i = all.pick_random()
	var t: Tile = tiles[p.y][p.x]
	t.spin = 0
	var tw := t.create_tween()
	tw.tween_property(t, "spin", 1.0, 2.4).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.tween_callback(func(): t.spin = 0)

func _unhint() -> void:
	_hint = []
	_idle = 0

func _draw_ring() -> void:
	var beat := .5 + .5 * sin(Time.get_ticks_msec() * .007)
	if chosen.x >= 0:
		_outline(chosen, Color(1, .95, .8), 1.0)
	for p in _hint:
		_outline(p, Color("ffc93c"), beat)

func _outline(p: Vector2i, c: Color, a: float) -> void:
	for i in 4:
		var b := StyleBoxFlat.new()
		b.draw_center = false
		b.border_color = Color(c, a * [1.0, .35, .2, .1][i])
		b.set_border_width_all(3)
		b.set_corner_radius_all(14 + i * 3)
		_ring.draw_style_box(b, Rect2(Vector2(p) * CELL, Vector2.ONE * CELL).grow(-3 + i * 3))

# ---------------------------------------------------------------- moves
func try_swap(a: Vector2i, b: Vector2i) -> void:
	busy = true
	_press = Vector2i(-1, -1)
	Sfx.play("swap")
	var works := logic.swap_works(a, b)
	await _slide(a, b)
	if not works:
		Sfx.play("bad")
		await _slide(a, b)
		busy = false
		return
	logic.swap(a, b)
	move_used.emit()
	await _resolve([b, a], logic.combo(a, b) if logic.is_combo(a, b) else {})

## For testing: sets off a bomb (or two) in the middle of the board without using a move.
func test_bomb(two: bool) -> void:
	if busy or not active:
		return
	busy = true
	choose(Vector2i(-1, -1))
	_unhint()
	var a := Vector2i(3, 4)
	var b := Vector2i(4, 4)
	for p in ([a, b] if two else [a]):
		logic.grid[p.y][p.x] = BoardLogic.BOMB_TYPE
		logic.spec[p.y][p.x] = BoardLogic.BOMB
		tiles[p.y][p.x].setup(BoardLogic.BOMB_TYPE, _mats[BoardLogic.BOMB_TYPE], BoardLogic.BOMB)
	if not two and logic.grid[b.y][b.x] == BoardLogic.BOMB_TYPE: # one was there already
		logic.grid[b.y][b.x] = 0
		logic.spec[b.y][b.x] = BoardLogic.PLAIN
		tiles[b.y][b.x].setup(0, _mats[0])
	Sfx.play("make")
	await get_tree().create_timer(.4).timeout
	await _slide(a, b)
	logic.swap(a, b)
	await _resolve([b, a], logic.combo(a, b))

func _slide(a: Vector2i, b: Vector2i) -> void:
	var ta: Tile = tiles[a.y][a.x]
	var tb: Tile = tiles[b.y][b.x]
	tiles[a.y][a.x] = tb
	tiles[b.y][b.x] = ta
	ta.z_index = 1
	for t in [ta, tb]: # the one you moved passes over the other
		var st := create_tween().set_trans(Tween.TRANS_SINE)
		st.tween_property(t, "scale", Vector2.ONE * (1.07 if t == ta else .95), .1).set_ease(Tween.EASE_OUT)
		st.tween_property(t, "scale", Vector2.ONE, .12).set_ease(Tween.EASE_IN_OUT)
	var tw := create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	tw.tween_property(ta, "position", pos_of(b), .2)
	tw.tween_property(tb, "position", pos_of(a), .2)
	await tw.finished
	ta.z_index = 0
	_ghosts()

## Plays rounds of clearing, falling and refilling until nothing more lines up.
func _resolve(pivots: Array, first := {}) -> void:
	var chain := 0
	while true:
		var s: Dictionary = first if not first.is_empty() else logic.step(pivots)
		first = {}
		pivots = []
		if s.is_empty():
			break
		chain += 1
		await _play_round(s, chain)
		await _drop()
	Engine.time_scale = 1
	if logic.find_move().is_empty():
		await _reshuffle()
	busy = false
	_idle = 0
	settled.emit()

func _play_round(s: Dictionary, chain: int) -> void:
	var hits: Array = s.delay.keys()
	var points := hits.size() * 10 * chain
	# A bomb swapped with a special turns every matching picture into that special first.
	if not s.turn.is_empty():
		for m in s.turn:
			var t: Tile = tiles[m.at.y][m.at.x]
			t.setup(t.type, _mats[t.type], m.kind)
			t.scale = Vector2.ONE * 1.18
			create_tween().tween_property(t, "scale", Vector2.ONE, .35).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
			_glint(pos_of(m.at), RIMS[t.type])
		Sfx.play("make")
		await get_tree().create_timer(.45, false).timeout
	var merging := {}
	for m in s.make:
		for p in m.from:
			merging[p] = m.at
	var big := false
	for f in s.fx:
		big = big or f.kind in ["nova", "big"]
	var soaked := _send_bomber(s) if Packs.look().has("bomber") else false
	if (chain >= 4 or big) and not soaked:
		_slow_down()
	var speaks := Packs.look().has("voices")
	Sfx.play("match%d" % mini(chain, 8), 1.0, -9.0 if speaks else 0.0)
	if speaks:
		_speak(hits, chain, big)
	if UI.phone():
		Input.vibrate_handheld(mini(12 + chain * 8 + s.fx.size() * 10, 90))
	var tw := create_tween().set_parallel()
	var sounds := {}
	for f in s.fx:
		var from: int = logic.grid[f.to.y][f.to.x] if f.kind == "zap" else logic.grid[f.at.y][f.at.x]
		f.tint = RIMS[from] if from >= 0 and f.kind != "nova" else Color("ff5fa6")
		tw.tween_callback(_effect.bind(f)).set_delay(f.wait)
		var n: String = {"row": "zap", "column": "zap", "zap": "zap", "nova": "nova"}.get(f.kind, "boom")
		if not sounds.has(n) or f.wait - sounds[n] > .16: # a big bang shouldn't be 20 sounds at once
			sounds[n] = f.wait
			tw.tween_callback(Sfx.play.bind(n, randf_range(.92, 1.08))).set_delay(f.wait)
	var mid := Vector2.ZERO
	var last := .0
	for p in hits:
		var t: Tile = tiles[p.y][p.x]
		tiles[p.y][p.x] = null
		mid += pos_of(p)
		var wait: float = s.delay[p]
		last = maxf(last, wait)
		t.z_index = 2
		if p in merging and wait == 0.0:
			tw.tween_property(t, "position", pos_of(merging[p]), .17).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
			tw.tween_callback(t.queue_free).set_delay(.18)
		else:
			if soaked and p in s.wet: # splashed, turns yellow, shivers, then pops
				tw.tween_callback(_splat.bind(pos_of(p))).set_delay(wait)
				tw.tween_property(t, "modulate", Color(1.35, 1.12, .25), .1).set_delay(wait)
				for i in 4:
					tw.tween_property(t, "rotation", [.12, -.12, .09, 0.0][i], .05).set_delay(wait + .05 + i * .05)
				wait += .26
				last = maxf(last, wait)
			tw.tween_property(t, "scale", Vector2.ONE * 1.05, .08).set_delay(wait).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
			tw.tween_property(t, "modulate", Color(1.7, 1.7, 1.7), .08).set_delay(wait)
			tw.tween_callback(_clear.bind(t)).set_delay(wait + .08)
	if not cover.is_empty():
		for p in hits:
			tw.tween_callback(_uncover.bind(p)).set_delay(s.delay[p] + (.34 if soaked and p in s.wet else .1))
		tw.tween_callback(_spark).set_delay(last + .14)
	logic.apply(s)
	for m in s.make:
		var t := _new_tile(m.type)
		t.setup(m.type, _mats[m.type], m.kind)
		t.position = pos_of(m.at)
		t.scale = Vector2.ZERO
		t.z_index = 3
		tiles[m.at.y][m.at.x] = t
		tw.tween_property(t, "scale", Vector2.ONE, .34).set_delay(.14).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.tween_callback(_glint.bind(pos_of(m.at), RIMS[m.type], true)).set_delay(.15)
		tw.tween_callback(Sfx.play.bind("make")).set_delay(.16)
		tw.tween_callback(func(): t.z_index = 0).set_delay(.46)
	_popup(mid / hits.size(), points, chain)
	scored.emit(points, chain + mini(s.fx.size(), 5))
	bonus.emit(s.make.size(), chain)
	if chain >= 3:
		_shout(chain)
	if chain >= 3 or not s.fx.is_empty():
		_shake(minf(3.0 + chain * 1.5 + s.fx.size() * 1.6 + (10.0 if big else 0.0), 20.0))
	tw.tween_interval(last + .2)
	await tw.finished

## Swaps a bomb's lightning for the pack's own character, and slows things down to suit him.
## Adds s.wet: the cells he aims at.
func _send_bomber(s: Dictionary) -> bool:
	var aims: Array = s.fx.filter(func(f): return f.kind == "zap" or f.kind == "nova")
	if aims.is_empty():
		return false
	s.fx = s.fx.filter(func(f): return f not in aims)
	var begin: float = aims.map(func(f): return f.wait).min()
	var who := Bomber.new()
	var slower := 1.6 if aims[0].kind == "nova" else 3.2
	var pace := func(t: float) -> float: # leaves room for his entrance, then takes it slower
		return t if t < begin else begin + who.lead + (t - begin) * slower
	for p in s.delay:
		s.delay[p] = pace.call(s.delay[p])
	for f in s.fx:
		f.wait = pace.call(f.wait)
	s.wet = {}
	who.sprinkler = aims[0].kind == "nova"
	who.rich = not UI.phone() and not UI.web()
	for p in (s.delay.keys() if who.sprinkler else aims.map(func(f): return f.to)):
		if s.delay.has(p) and p not in s.wet:
			s.wet[p] = true
			who.targets.append([pos_of(p), s.delay[p] - begin])
	who.targets.sort_custom(func(a, b): return a[1] < b[1])
	who.position = pos_of(aims[0].at).clamp(Vector2(190, 190), Vector2.ONE * SIZE - Vector2(190, 175))
	create_tween().tween_callback(_fx.add_child.bind(who)).set_delay(maxf(.01, begin))
	return true

func _splat(at: Vector2) -> void:
	var e := Splat.new()
	e.rich = not UI.phone() and not UI.web()
	e.position = at
	_fx.add_child(e)

## One voice per match, from whoever there was most of. Big moments set everybody off.
func _speak(hits: Array, chain: int, big: bool) -> void:
	if chain >= 4 or big:
		Sfx.play_file(Packs.look().everybody, randf_range(.96, 1.05))
		return
	var count := {}
	for p in hits:
		var k: int = tiles[p.y][p.x].type
		if k < Packs.SLOTS and Packs.shows_default(k):
			count[k] = count.get(k, 0) + 1
	var who := -1
	for k in count:
		if who < 0 or count[k] > count[who]:
			who = k
	if who >= 0:
		Sfx.speak(who)

# ---------------------------------------------------------------- Reveal mode
## twice: how many spots need clearing two times. An empty board means another mode.
func set_cover(on: bool, twice := 0, pattern := 0) -> void:
	cover = []
	_lift = {}
	peek.alpha = 1.0 if on else 0.0
	if on:
		var order := range(N * N)
		order.sort_custom(func(a, b): return _rank(a, pattern) < _rank(b, pattern))
		for r in N:
			var row := []
			row.resize(N)
			row.fill(1)
			cover.append(row)
		for i in mini(twice, N * N):
			cover[order[i] / N][order[i] % N] = 2
	_lid.queue_redraw()
	_frames.queue_redraw()

func _rank(i: int, pattern: int) -> float: # lays the double spots out in a shape
	var p := Vector2(i % N - 3.5, i / N - 3.5)
	match pattern % 4:
		0: return p.length()
		1: return minf(absf(p.x), absf(p.y)) + p.length() * .01
		2: return absf(absf(p.x) - absf(p.y)) + p.length() * .01
	return -maxf(absf(p.x), absf(p.y)) + p.length() * .01

func covered() -> int:
	var n := 0
	for row in cover:
		for v in row:
			n += v
	return n

func _uncover(p: Vector2i) -> void:
	if cover.is_empty() or cover[p.y][p.x] == 0:
		return
	cover[p.y][p.x] -= 1
	_lid.queue_redraw()
	_frames.queue_redraw()
	if cover[p.y][p.x] == 0: # the cover melts away
		var tw := create_tween()
		tw.tween_method(func(a: float):
			_lift[p] = a
			_lid.queue_redraw(), 1.0, 0.0, .45).set_trans(Tween.TRANS_SINE)
		tw.tween_callback(func(): _lift.erase(p))

func _spark() -> void:
	var left := []
	for r in N:
		for c in N:
			if cover[r][c] > 0:
				left.append(Vector2i(c, r))
	if left.is_empty() or covered() > NEARLY:
		return
	var p: Vector2i = left.pick_random()
	_glint(pos_of(p), Color("ffc93c"))
	_uncover(p)

func _ghosts() -> void:
	for r in N:
		for c in N:
			var t: Tile = tiles[r][c]
			var want := 1.0 if not cover.is_empty() and cover[r][c] == 0 else 0.0
			if t and t.ghost != want:
				t.create_tween().tween_property(t, "ghost", want, .2)

func _best_move() -> Array:
	var best := []
	var top := -1.0
	for m in logic.all_moves():
		var v := 9.0 + randf()
		if not logic.is_combo(m[0], m[1]):
			logic.swap(m[0], m[1])
			v = randf() * .5
			for p in logic.matches():
				v += 1.1 if cover[p.y][p.x] > 0 else .1
			logic.swap(m[0], m[1])
		if v > top:
			top = v
			best = m
	return best

func _draw_lid() -> void:
	for r in cover.size():
		for c in N:
			var a: float = 1.0 if cover[r][c] > 0 else _lift.get(Vector2i(c, r), 0.0)
			if a > 0:
				_lid.draw_rect(Rect2(c * CELL, r * CELL, CELL + .5, CELL + .5), Color(.085, .015, .05, .985 * a))

func _draw_frames() -> void:
	for r in cover.size():
		for c in N:
			if cover[r][c] < 2:
				continue
			var a := Vector2(c, r) * CELL + Vector2.ONE * 5
			var s := CELL - 10
			for q in [Vector2(0, 0), Vector2(1, 0), Vector2(0, 1), Vector2(1, 1)]: # gold corners
				var at: Vector2 = a + q * s
				var d := Vector2(1 - q.x * 2, 1 - q.y * 2)
				var pts := PackedVector2Array([at + Vector2(0, d.y * 26), at, at + Vector2(d.x * 26, 0)])
				_frames.draw_polyline(pts, Color(.18, .05, .02), 11)
				_frames.draw_polyline(pts, Color("ffd25e"), 6)

func _drop() -> void:
	var falls := logic.collapse()
	var drop := create_tween().set_parallel()
	drop.tween_interval(.02)
	for f in falls:
		var to := Vector2i(f[0], f[2])
		var t: Tile
		if f[1] >= 0:
			t = tiles[f[1]][f[0]]
			tiles[f[1]][f[0]] = null
		else:
			t = _new_tile(logic.grid[to.y][to.x])
			t.position = pos_of(Vector2i(f[0], f[1]))
		tiles[to.y][to.x] = t
		_fall(drop, t, pos_of(to), .165 * sqrt(f[2] - f[1]), f[0] * .01)
	# Whatever a column lands on takes the knock.
	var landed := {}
	for f in falls:
		landed[f[0]] = maxi(landed.get(f[0], 0), f[2])
	for c in landed:
		for r in range(landed[c] + 1, mini(N, landed[c] + 4)):
			var under: Tile = tiles[r][c]
			var give: float = .965 + .01 * (r - landed[c])
			drop.tween_property(under, "scale", Vector2(2 - give, give), .06).set_delay(.2 + r * .012)
			drop.tween_property(under, "scale", Vector2.ONE, .2).set_delay(.27 + r * .012).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	await drop.finished
	_ghosts()
	Sfx.play("land", randf_range(.9, 1.1))

## The tile burns away into light and throws a few sparks.
func _clear(t: Tile) -> void:
	var s := Pop.new()
	s.setup(Packs.texture(t.type), RIMS[t.type])
	s.position = t.position
	_fx.add_child(s)
	if _fx.get_child_count() < (40 if UI.phone() else 130):
		_burst(t.position, RIMS[t.type])
	t.queue_free()

func _glint(at: Vector2, tint: Color, under := false) -> void:
	var e := Fx.new()
	e.kind = "glint"
	e.position = at
	e.tint = tint
	_fx.add_child(e)
	if under:
		e.z_index = 2

func _effect(f: Dictionary) -> void:
	var e := Fx.new()
	e.kind = f.kind
	e.position = pos_of(f.at)
	e.to = pos_of(f.to) - pos_of(f.at)
	e.span = SIZE
	e.tint = f.get("tint", Color("ff5fa6"))
	if f.kind in ["blast", "big"]:
		e.tint = e.tint.lerp(Color("ffc065"), .5)
	_fx.add_child(e)

## A beat of slow motion for the big moments.
func _slow_down() -> void:
	var tw := create_tween().set_ignore_time_scale().set_trans(Tween.TRANS_SINE)
	tw.tween_property(Engine, "time_scale", .42, .1)
	tw.tween_interval(.3)
	tw.tween_property(Engine, "time_scale", 1.0, .35)

func _shout(chain: int) -> void:
	var words := ["Sweet!", "Hot!", "On fire!", "Unreal!", "Legendary!"]
	var tint := Color("ff4f9c") if chain % 2 else Color("ffb52e")
	var l := Label.new()
	l.text = words[mini(chain - 3, words.size() - 1)]
	l.add_theme_font_override("font", UI.font(800))
	l.add_theme_font_size_override("font_size", mini(104 + chain * 8, 144))
	l.add_theme_color_override("font_color", Color.WHITE)
	l.add_theme_color_override("font_outline_color", Color(.12, 0, .06, .9))
	l.add_theme_constant_override("outline_size", 20)
	l.z_index = 8
	l.material = ShaderMaterial.new()
	l.material.shader = load("res://shaders/word.gdshader")
	l.material.set_shader_parameter("tint", tint)
	var bar := Sprite2D.new() # a flare of light behind the word
	bar.texture = Fx.glow()
	bar.material = _add
	bar.modulate = Color(tint, 0)
	bar.position = Vector2(SIZE / 2, SIZE * .35)
	bar.scale = Vector2(4, .5)
	bar.z_index = 7
	_fx.add_child(bar)
	_fx.add_child(l)
	l.size = l.get_combined_minimum_size()
	l.material.set_shader_parameter("size", l.size)
	l.pivot_offset = l.size / 2
	l.position = Vector2(SIZE, SIZE * .7) / 2 - l.size / 2
	l.scale = Vector2.ONE * 1.45
	l.modulate.a = 0
	var tw := create_tween().set_ignore_time_scale().set_parallel()
	tw.tween_property(l, "scale", Vector2.ONE, .38).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	tw.tween_property(l, "modulate:a", 1.0, .16)
	tw.tween_property(bar, "modulate:a", .9, .12)
	tw.tween_property(bar, "scale", Vector2(17, .9), .5).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	tw.tween_property(bar, "modulate:a", 0.0, .5).set_delay(.2)
	tw.tween_method(func(v: float): l.material.set_shader_parameter("sweep", v), 0.0, 1.0, .6).set_delay(.15)
	tw.tween_property(l, "scale", Vector2.ONE * 1.05, .6).set_delay(.38)
	tw.tween_property(l, "modulate:a", 0.0, .26).set_delay(.72)
	tw.chain().tween_callback(l.queue_free)
	tw.tween_callback(bar.queue_free)

func _reshuffle() -> void:
	message.emit("No moves left. Shuffling!")
	Sfx.play("shuffle")
	logic.shuffle()
	var out := create_tween().set_parallel()
	for r in N:
		for c in N:
			out.tween_property(tiles[r][c], "scale:x", 0.0, .2).set_delay((r + c) * .02).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	await out.finished
	var back := create_tween().set_parallel()
	for r in N:
		for c in N:
			var t: Tile = tiles[r][c]
			t.setup(logic.grid[r][c], _mats[logic.grid[r][c]], logic.spec[r][c])
			back.tween_property(t, "scale:x", 1.0, .24).set_delay((r + c) * .02).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	await back.finished

# ---------------------------------------------------------------- effects
## Sparks, stretched along the way they fly.
func _burst(at: Vector2, c: Color) -> void:
	if _spark_tex == null:
		var img := Image.create(16, 64, false, Image.FORMAT_RGBA8)
		for y in 64:
			for x in 16:
				var v := Vector2((x - 7.5) / 7.5, (y - 31.5) / 31.5)
				img.set_pixel(x, y, Color(1, 1, 1, clampf(exp(-v.x * v.x * 6 - v.y * v.y * 4) - .02, 0, 1)))
		_spark_tex = ImageTexture.create_from_image(img)
	var p := CPUParticles2D.new()
	p.texture = _spark_tex
	p.material = _add
	p.position = at
	p.z_index = 5
	p.one_shot = true
	p.explosiveness = 1
	p.particle_flag_align_y = true
	p.amount = 6 if UI.phone() else 11
	p.lifetime = .6
	p.lifetime_randomness = .5
	p.spread = 180
	p.gravity = Vector2(0, 260)
	p.initial_velocity_min = 130
	p.initial_velocity_max = 430
	p.damping_min = 260
	p.damping_max = 520
	p.scale_amount_min = .28
	p.scale_amount_max = .7
	var thin := Curve.new()
	thin.add_point(Vector2(0, 1))
	thin.add_point(Vector2(1, 0))
	p.scale_amount_curve = thin
	var fade := Gradient.new()
	fade.colors = PackedColorArray([Color(1, .97, .92), c.lerp(Color.WHITE, .25), Color(c, 0)])
	fade.offsets = PackedFloat32Array([0, .3, 1])
	p.color_ramp = fade
	_fx.add_child(p)
	p.emitting = true
	p.finished.connect(p.queue_free)

func _popup(at: Vector2, points: int, chain: int) -> void:
	var box := Node2D.new()
	box.z_index = 8
	_fx.add_child(box)
	var wide := 0.0
	for i in (1 if chain == 1 else 2):
		var l := Label.new()
		l.text = "+%d" % points if i == 0 else "Chain x%d" % chain
		l.add_theme_font_override("font", UI.font(800))
		l.add_theme_font_size_override("font_size", mini(42 + chain * 6, 72) if i == 0 else 26)
		l.add_theme_color_override("font_color", Color("fff6e4") if i == 0 else Color("ffc93c"))
		l.add_theme_color_override("font_outline_color", Color(.12, 0, .06, .85))
		l.add_theme_constant_override("outline_size", 10)
		l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, .35))
		l.add_theme_constant_override("shadow_offset_y", 3)
		box.add_child(l)
		l.size = l.get_combined_minimum_size()
		l.position = Vector2(-l.size.x / 2, -l.size.y / 2 if i == 0 else 22.0 + chain * 2)
		wide = maxf(wide, l.size.x)
	box.position = at.clamp(Vector2(wide / 2, 70), Vector2(SIZE - wide / 2, SIZE - 50))
	box.scale = Vector2.ONE * .7
	box.modulate.a = 0
	var tw := create_tween().set_parallel()
	tw.tween_property(box, "scale", Vector2.ONE, .24).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(box, "modulate:a", 1.0, .1)
	tw.tween_property(box, "position:y", box.position.y - 58, .95).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
	tw.tween_property(box, "modulate:a", 0.0, .35).set_delay(.6)
	tw.chain().tween_callback(box.queue_free)

func _shake(power: float) -> void:
	if _jolt <= 0:
		set_meta("home", position)
	_jolt = maxf(_jolt, power * .8)

## The shake is a smooth wobble that dies away, not a rattle.
func _sway(dt: float) -> void:
	if _jolt <= 0:
		return
	_jolt_t += dt
	_jolt = _jolt * exp(-dt * 7.5) - dt * .8
	var home: Vector2 = get_meta("home")
	if _jolt <= 0:
		_jolt = 0
		position = home
		return
	var t := _jolt_t * 34
	position = home + Vector2(sin(t) + .5 * sin(t * 1.7 + 1), cos(t * 1.13) + .5 * sin(t * 2.1)) * .65 * _jolt

## Shockwaves bend the board as they pass (computers only).
func _bend_light() -> void:
	if UI.phone():
		return
	var waves := []
	for e in _fx.get_children():
		if e is Fx and e.push > .3 and waves.size() < 3:
			waves.append(Vector4(e.position.x, e.position.y, e.radius, e.push))
	_ripple.visible = not waves.is_empty()
	if _ripple.visible:
		while waves.size() < 3:
			waves.append(Vector4.ZERO)
		_ripple.material.set_shader_parameter("waves", PackedVector4Array(waves))
