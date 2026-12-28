class_name Tile
extends Node2D
## One picture on the board. Specials get a glowing, moving mark on top.
const QUAD := 116.0
var type := 0
var special := 0
var spin := 0.0: # 0 to 1 takes the record round twice
	set(v):
		spin = v
		queue_redraw()
const SMALL := .74
var ghost := 0.0: # 1 draws the tile smaller, so the picture behind shows around it
	set(v):
		ghost = v
		if _mark:
			_mark.scale = Vector2.ONE * lerpf(1, SMALL, ghost)
		queue_redraw()
var _mark: Node2D

func setup(t: int, mat: Material, kind := 0) -> void:
	type = t
	special = kind
	material = mat
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	if kind > 0 and _mark == null:
		_mark = Node2D.new()
		_mark.draw.connect(_draw_mark)
		_mark.scale = Vector2.ONE * lerpf(1, SMALL, ghost)
		add_child(_mark)
	if _mark:
		_mark.visible = kind > 0
	set_process(kind > 0)
	queue_redraw()

func _ready() -> void:
	set_process(special > 0)

func _process(_dt: float) -> void:
	_mark.queue_redraw()

func _draw() -> void:
	var q := QUAD * lerpf(1, SMALL, ghost)
	draw_texture_rect(Packs.texture(type), Rect2(-q / 2, -q / 2, q, q), false, Color(spin, ghost, 0))

func _draw_mark() -> void:
	var t := Time.get_ticks_msec() * .001
	var beat := .5 + .5 * sin(t * 6.0)
	if special == BoardLogic.ROW or special == BoardLogic.COLUMN:
		_mark.draw_set_transform(Vector2.ZERO, 0.0 if special == BoardLogic.ROW else PI / 2)
		for g in 3:
			_mark.draw_rect(Rect2(-46, -5 - g * 4, 92, 10 + g * 8), Color(1, .95, .75, [.75, .22, .12][g] * (.7 + .3 * beat)))
		var out := 3.0 * beat
		for s in [-1.0, 1.0]:
			var tip := PackedVector2Array([Vector2(s * (46 + out), 0), Vector2(s * (26 + out), -18), Vector2(s * (26 + out), 18)])
			_mark.draw_colored_polygon(tip, Color.WHITE)
			_mark.draw_polyline(tip + PackedVector2Array([tip[0]]), Color("e01c70"), 3, true)
	elif special == BoardLogic.BLAST:
		for g in 3:
			_mark.draw_arc(Vector2.ZERO, 36 + beat * 4, 0, TAU, 40, Color(1, .85, .4, [.95, .3, .15][g]), 5 + g * 6, true)
		for i in 8:
			var d := Vector2.from_angle(i * TAU / 8 + t * .9)
			_mark.draw_line(d * 24, d * (31 + beat * 5), Color.WHITE, 5, true)
	elif special == BoardLogic.BOMB:
		for i in 6:
			var a := i * 2.4 + t * .7
			var p := Vector2.from_angle(a) * (12 + 22 * fmod(i * .37, 1.0))
			var s := maxf(0, sin(t * 4.0 + i * 1.9)) * 13
			_mark.draw_line(p - Vector2(s, 0), p + Vector2(s, 0), Color(1, 1, 1, .9), 2.5, true)
			_mark.draw_line(p - Vector2(0, s), p + Vector2(0, s), Color(1, 1, 1, .9), 2.5, true)
