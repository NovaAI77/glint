class_name Fx
extends Node2D
## Lightning, shockwaves and flashes for the special tiles.
var kind := ""
var to := Vector2.ZERO       # where a zap ends, measured from this node
var tint := Color.WHITE
var span := 800.0            # board size
var _age := 0.0
var _life := .45
var _bolts: Array = []
var _next := 0.0

func _ready() -> void:
	z_index = 6
	var m := CanvasItemMaterial.new()
	m.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	material = m
	_life = {"nova": 1.1, "big": .7, "zap": .32, "streak": .34}.get(kind, .45)

func _process(dt: float) -> void:
	_age += dt
	if _age > _life:
		queue_free()
		return
	_next -= dt
	if _next <= 0: # new crackle a few times a second
		_next = .045
		_bolts = []
		match kind:
			"row": _bolts = [_bolt(Vector2(-position.x, 0), Vector2(span - position.x, 0), 20), _bolt(Vector2(-position.x, 0), Vector2(span - position.x, 0), 34)]
			"column": _bolts = [_bolt(Vector2(0, -position.y), Vector2(0, span - position.y), 20), _bolt(Vector2(0, -position.y), Vector2(0, span - position.y), 34)]
			"zap": _bolts = [_bolt(Vector2.ZERO, to, 16)]
	queue_redraw()

func _bolt(a: Vector2, b: Vector2, wild: float) -> PackedVector2Array:
	var n := maxi(3, int(a.distance_to(b) / 38))
	var side := (b - a).normalized().orthogonal()
	var out := PackedVector2Array([a])
	for i in range(1, n):
		out.append(a.lerp(b, float(i) / n) + side * randf_range(-wild, wild))
	out.append(b)
	return out

func _draw() -> void:
	var k := _age / _life
	var a := 1.0 - k
	var pink := Color(1, .25, .6)
	var gold := Color(1, .8, .35)
	if kind == "row" or kind == "column":
		for g in 3:
			var h := (14.0 + g * 26) * (1 - k * .6)
			var r := Rect2(-position.x, -h / 2, span, h) if kind == "row" else Rect2(-h / 2, -position.y, h, span)
			draw_rect(r, Color(pink if g else gold, a * [.55, .22, .10][g]))
	for b in _bolts:
		draw_polyline(b, Color(pink, a * .5), 13, true)
		draw_polyline(b, Color(1, .95, .85, a), 4, true)
	if kind == "streak":
		var side := to.normalized().orthogonal() * 30 * a
		var tail := to * k
		for g in 3:
			var wide: float = [.35, .7, 1.1][g]
			draw_colored_polygon(PackedVector2Array([tail, to + side * wide, to * 1.05, to - side * wide]), Color(tint if g else Color.WHITE, a * [.6, .4, .22][g]))
	if kind == "zap":
		draw_circle(to, 34 * a, Color(gold, a * .5))
	if kind in ["blast", "big", "nova"]:
		var size: float = {"blast": 190.0, "big": 330.0, "nova": 1150.0}[kind]
		var r := size * (1 - pow(1 - k, 3))
		for g in 3:
			draw_arc(Vector2.ZERO, r - g * 10, 0, TAU, 72, Color([Color.WHITE, gold, pink][g], a * [.9, .6, .35][g]), 8 + g * 14, true)
		draw_circle(Vector2.ZERO, size * .45 * a, Color(gold, a * .35))
