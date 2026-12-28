class_name Shards
extends Node2D
## A tile's picture, broken into pieces that fly off.
const HALF := 46.0
var _tex: Texture2D
var _rim: Color
var _bits: Array = []
var _age := 0.0
const LIFE := .95

func setup(tex: Texture2D, rim: Color, push: Vector2) -> void:
	_tex = tex
	_rim = rim
	z_index = 5
	var mid := Vector2(randf_range(-14, 14), randf_range(-14, 14))
	var edge := []
	var count := 6 if UI.phone() else 9
	for i in count: # walk round the square's edge
		var a := (i + randf_range(-.3, .3)) * TAU / count
		var d := Vector2.from_angle(a)
		edge.append(d * HALF / maxf(absf(d.x), absf(d.y)))
	for i in count:
		var pts := [mid, edge[i], edge[(i + 1) % count]]
		var c: Vector2 = (pts[0] + pts[1] + pts[2]) / 3
		var shape := PackedVector2Array()
		var uv := PackedVector2Array()
		for p in pts:
			shape.append(p - c)
			uv.append(p / (HALF * 2) + Vector2(.5, .5))
		_bits.append({"shape": shape, "uv": uv, "pos": c, "turn": 0.0,
				"vel": c.normalized() * randf_range(120, 330) + push * 220 + Vector2(0, -randf_range(40, 200)),
				"spin": randf_range(-9, 9)})

func _process(dt: float) -> void:
	_age += dt
	if _age > LIFE:
		queue_free()
		return
	for b in _bits:
		b.vel.y += 1100 * dt
		b.pos += b.vel * dt
		b.turn += b.spin * dt
	queue_redraw()

func _draw() -> void:
	var a := clampf((LIFE - _age) / .35, 0, 1)
	var flash := 1.0 + maxf(0, 1 - _age * 9) * 1.4
	for b in _bits:
		draw_set_transform(b.pos, b.turn, Vector2.ONE * (.65 + .35 * a))
		draw_colored_polygon(b.shape, Color(flash, flash, flash, a), b.uv, _tex)
		draw_line(b.shape[1], b.shape[2], Color(_rim, a), 4, true)
