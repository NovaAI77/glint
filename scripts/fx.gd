class_name Fx
extends Node2D
## Beams, light trails and shockwaves for the special tiles.
const HEAD_SPEED := 2800.0 # the blaster's light travels as fast as its tiles break
const FLIGHT := .2         # how long a bomb's light takes to arrive
var kind := ""
var to := Vector2.ZERO       # where a zap ends, measured from this node
var tint := Color("ff5fa6")
var span := 800.0            # board size
var radius := 0.0            # of the shockwave, for the ripple
var push := 0.0
var _age := 0.0
var _life := .5
var _bend := Vector2.ZERO
var _lines: Array = []
var _quad := Rect2()
var _hit := false
static var _white: Texture2D
static var _soft: Texture2D
static var _band: Texture2D

## A soft round glow with no visible edge.
static func glow() -> Texture2D:
	if _soft == null:
		var img := Image.create(64, 64, false, Image.FORMAT_RGBA8)
		for y in 64:
			for x in 64:
				var r := Vector2(x - 31.5, y - 31.5).length() / 31.5
				img.set_pixel(x, y, Color(1, 1, 1, clampf(exp(-r * r * 5.5) - .004, 0, 1) if r < 1 else 0.0))
		_soft = ImageTexture.create_from_image(img)
	return _soft

static func white() -> Texture2D:
	if _white == null:
		var img := Image.create(4, 4, false, Image.FORMAT_RGBA8)
		img.fill(Color.WHITE)
		_white = ImageTexture.create_from_image(img)
	return _white

static func _across() -> Texture2D: # soft at both edges of a line
	if _band == null:
		var img := Image.create(4, 32, false, Image.FORMAT_RGBA8)
		for y in 32:
			var r := (y - 15.5) / 15.5
			for x in 4:
				img.set_pixel(x, y, Color(1, 1, 1, clampf(exp(-r * r * 4.5) - .011, 0, 1)))
		_band = ImageTexture.create_from_image(img)
	return _band

func _ready() -> void:
	z_index = 6
	match kind:
		"row", "column":
			var m := _shader("beam")
			var from := position.x if kind == "row" else position.y
			var far := maxf(from, span - from)
			_life = far / HEAD_SPEED + .34
			m.set_shader_parameter("size", Vector2(span, 170))
			m.set_shader_parameter("origin", from)
			_quad = Rect2(-from, -85, span, 170)
			if kind == "column":
				rotation = PI / 2
		"blast", "big", "nova", "glint":
			_life = {"blast": .52, "big": .72, "nova": 1.15, "glint": .4}[kind]
			var full: float = {"blast": 560.0, "big": 960.0, "nova": 2300.0, "glint": 220.0}[kind]
			var m := _shader("wave")
			m.set_shader_parameter("size", full)
			m.set_shader_parameter("trail", {"blast": 46.0, "big": 74.0, "nova": 130.0, "glint": 16.0}[kind])
			m.set_shader_parameter("flash_size", {"blast": 105.0, "big": 170.0, "nova": 150.0, "glint": 40.0}[kind])
			_quad = Rect2(Vector2.ONE * -full / 2, Vector2.ONE * full)
		"zap":
			_life = FLIGHT + .26
			_bend = to * .5 + to.orthogonal().normalized() * to.length() * randf_range(.16, .3) * [-1, 1].pick_random()
			var add := CanvasItemMaterial.new()
			add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
			material = add
			for i in 2:
				var l := Line2D.new()
				l.texture = _across()
				l.texture_mode = Line2D.LINE_TEXTURE_STRETCH
				l.width = [44.0, 15.0][i]
				l.joint_mode = Line2D.LINE_JOINT_ROUND
				l.use_parent_material = true
				var c := Curve.new()
				c.add_point(Vector2(0, 0))
				c.add_point(Vector2(1, 1))
				l.width_curve = c
				var g := Gradient.new()
				var tone: Color = [Color(tint, .85), Color(1, .97, .92)][i]
				g.colors = PackedColorArray([Color(tone, 0), tone])
				l.gradient = g
				add_child(l)
				_lines.append(l)
	_step()

func _shader(n: String) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/%s.gdshader" % n)
	m.set_shader_parameter("tint", tint)
	material = m
	return m

func _process(dt: float) -> void:
	_age += dt
	if _age > _life:
		queue_free()
		return
	_step()

func _step() -> void:
	var k := _age / _life
	match kind:
		"row", "column":
			material.set_shader_parameter("reach", _age * HEAD_SPEED)
			material.set_shader_parameter("cool", smoothstep(_life - .34, _life, _age))
		"blast", "big", "glint":
			radius = {"blast": 215.0, "big": 400.0, "glint": 74.0}[kind] * (1 - pow(1 - k, 3.2))
			push = {"blast": 9.0, "big": 15.0, "glint": 0.0}[kind] * pow(1 - k, 1.4)
			_wave(pow(1 - k, 1.7), pow(1 - k, 3.4) * smoothstep(0, .12, k) * (.75 if kind != "glint" else .55))
		"nova": # gathers for a moment, then goes out just ahead of the tiles
			radius = maxf(0, _age - .25) / .07 * Board.CELL
			push = 20.0 * smoothstep(0, .1, _age - .25) * pow(1 - k, .8)
			_wave(pow(1 - k, .7), smoothstep(0, .25, _age) if _age < .25 else pow(clampf(1 - (_age - .25) / .5, 0, 1), 2))
		"zap":
			_trail()

func _wave(strength: float, flash: float) -> void:
	material.set_shader_parameter("radius", radius)
	material.set_shader_parameter("strength", strength)
	material.set_shader_parameter("flash", flash)

func _trail() -> void:
	var head := ease(clampf(_age / FLIGHT, 0, 1), 1.5)
	var tail := smoothstep(.06, FLIGHT + .16, _age)
	for l in _lines:
		var pts := PackedVector2Array()
		for i in 15:
			var t := lerpf(tail, head, i / 14.0)
			pts.append((_bend * 2 * t * (1 - t)) + to * t * t)
		l.points = pts
		l.modulate.a = 1 - smoothstep(FLIGHT, _life, _age)
	if head >= 1 and not _hit: # it lands
		_hit = true
		var e := Fx.new()
		e.kind = "glint"
		e.position = position + to
		e.tint = tint
		get_parent().add_child(e)
	queue_redraw()

func _draw() -> void:
	if kind != "zap":
		draw_texture_rect(white(), _quad, false)
	elif not _hit and not _lines.is_empty() and _lines[0].points.size():
		var at: Vector2 = _lines[0].points[-1]
		draw_texture_rect(glow(), Rect2(at - Vector2.ONE * 58, Vector2.ONE * 116), false, Color(tint, .9))
		draw_texture_rect(glow(), Rect2(at - Vector2.ONE * 24, Vector2.ONE * 48), false, Color(1, .98, .94))
