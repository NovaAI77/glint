class_name Splat
extends Node2D
## Where the stream lands: a splash crown and a wet patch that runs down and dries up.
var rich := false
var _age := 0.0
var _life := .7
var _blobs: Array = []
var _wet: ColorRect

func _ready() -> void:
	z_index = 6
	_life = 1.7 if rich else .7
	if rich:
		_wet = ColorRect.new()
		_wet.size = Vector2(150, 220)
		_wet.position = Vector2(-75, -73)
		_wet.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_wet.material = ShaderMaterial.new()
		_wet.material.shader = preload("res://shaders/splat.gdshader")
		_wet.material.set_shader_parameter("seed", randf() * 50)
		add_child(_wet)
	else:
		for i in 6:
			var d := Vector2.from_angle(i * TAU / 6 + randf()) * randf_range(8, 30)
			_blobs.append([d, randf_range(8, 15)])
		_blobs.append([Vector2.ZERO, 24.0])
	var p := CPUParticles2D.new()
	p.texture = preload("res://art/packs/dogs/drop.svg")
	p.one_shot = true
	p.explosiveness = .92
	p.amount = 26 if rich else 9
	p.lifetime = .8
	p.direction = Vector2.UP
	p.spread = 70
	p.gravity = Vector2(0, 1050)
	p.initial_velocity_min = 110
	p.initial_velocity_max = 430
	p.scale_amount_min = .06
	p.scale_amount_max = .30 if rich else .24
	add_child(p)
	p.emitting = true

func _process(dt: float) -> void:
	_age += dt
	if _age > _life:
		queue_free()
	if _wet:
		_wet.material.set_shader_parameter("age", _age)
		_wet.material.set_shader_parameter("fade", clampf((_life - _age) / (_life * .4), 0, 1))
	queue_redraw()

func _draw() -> void:
	var fade := clampf((_life - _age) / (_life * .45), 0, 1)
	var grow := 1 - pow(1 - clampf(_age / .16, 0, 1), 3)
	for layer in [[1.0, Color(.68, .40, .02, fade)], [.78, Color(1, .80, .16, fade)]]: # all the dark, then all the bright, so they join up
		for b in _blobs:
			draw_circle(b[0] * grow, b[1] * grow * layer[0], layer[1], true, -1, true)
	if not rich:
		draw_circle(Vector2(-7, -8) * grow, 5 * grow, Color(1, 1, .9, fade), true, -1, true)
	if _age < .28: # the crown
		var k := _age / .28
		draw_set_transform(Vector2.ZERO, 0, Vector2(1, .45))
		draw_arc(Vector2.ZERO, 14 + 48 * k, 0, TAU, 40, Color(1, .9, .4, (1 - k) * .9), 7 * (1 - k) + 1, true)
