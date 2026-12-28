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
var blur := Vector2.ZERO # how far it moves while the "camera shutter" is open
var _was := Vector2.INF
static var _marks := {}

func setup(t: int, mat: Material, kind := 0) -> void:
	type = t
	special = kind
	material = mat
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	if kind > 0 and _mark == null:
		_mark = Node2D.new()
		_mark.draw.connect(func(): _mark.draw_texture_rect(Fx.white(), Rect2(-QUAD / 2, -QUAD / 2, QUAD, QUAD), false))
		_mark.scale = Vector2.ONE * lerpf(1, SMALL, ghost)
		add_child(_mark)
	if _mark:
		_mark.visible = kind > 0
		if kind > 0:
			_mark.material = mark(kind)
	queue_redraw()

static func mark(kind: int) -> ShaderMaterial:
	if kind not in _marks:
		var m := ShaderMaterial.new()
		m.shader = load("res://shaders/mark.gdshader")
		m.set_shader_parameter("kind", kind)
		_marks[kind] = m
	return _marks[kind]

## Works out the motion blur from how fast the tile is really moving.
func _process(dt: float) -> void:
	if position == _was and blur == Vector2.ZERO:
		return
	var v := Vector2.ZERO
	if _was != Vector2.INF and dt > 0:
		v = ((position - _was) / dt * .015).limit_length(42)
	_was = position
	v = v.rotated(-rotation)
	blur = blur.lerp(v, .7) if v != Vector2.ZERO else blur * .35
	if blur.length() < 1.5:
		blur = Vector2.ZERO
	if _mark: # marks fade a little at speed, since they don't smear
		_mark.modulate = Color.WHITE * (1 - blur.length() / 70)
	queue_redraw()

func _draw() -> void:
	var q := QUAD * lerpf(1, SMALL, ghost)
	var room := Vector2.ONE * q + blur.abs() # space for the smear
	var tex := Packs.texture(type)
	var px := tex.get_size() / q
	draw_texture_rect_region(tex, Rect2(-room / 2, room), Rect2(tex.get_size() / 2 - room * px / 2, room * px),
			Color(spin, ghost, blur.x / q, 1 + blur.y / q), false, false)
