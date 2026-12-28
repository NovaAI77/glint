class_name Bomber
extends Node2D
## The Dogs pack bomb: the terrier hops out, does his business on every target, and trots off.
const SIZE := 330.0
const START := Vector2(-49, 52)  # where it comes from, measured from the middle of his picture
var targets: Array = []          # [position, seconds from now], in order
var sprinkler := false           # two bombs: he spins and soaks everything
var lead := .85                  # hop out, look pleased, get ready
var rich := false                # detailed liquid (PC) or a lighter version (phones, web)
var _age := 0.0
var _done := 0.0
var _dog := Sprite2D.new()
var _jets: Array = []            # Line2D when rich
var _spray: CPUParticles2D
var _sound: AudioStreamPlayer
var _flip := 1.0
var _left := false
var _paths: Array = []

func _ready() -> void:
	z_index = 9
	_done = targets[-1][1] + .12
	var side := 0.0
	for t in targets:
		side += t[0].x - position.x
	_flip = -1.0 if side > 0 else 1.0 # he points his back end at most of them
	_dog.texture = load(Packs.look().bomber)
	_dog.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_dog.scale = Vector2.ZERO
	if rich:
		var white := GradientTexture2D.new()
		white.gradient = Gradient.new()
		white.gradient.colors = PackedColorArray([Color.WHITE, Color.WHITE])
		white.width = 8
		white.height = 8
		for i in (6 if sprinkler else 2):
			var l := Line2D.new()
			l.texture = white
			l.texture_mode = Line2D.LINE_TEXTURE_STRETCH
			l.joint_mode = Line2D.LINE_JOINT_ROUND
			l.width = 30 if i == 0 or sprinkler else 13
			l.material = ShaderMaterial.new()
			l.material.shader = preload("res://shaders/stream.gdshader")
			l.material.set_shader_parameter("seed", i * 3.7)
			add_child(l)
			_jets.append(l)
		_spray = CPUParticles2D.new() # stray drops falling out of the stream
		_spray.texture = preload("res://art/packs/dogs/drop.svg")
		_spray.amount = 70
		_spray.lifetime = .7
		_spray.local_coords = false
		_spray.emission_shape = CPUParticles2D.EMISSION_SHAPE_POINTS
		_spray.spread = 180
		_spray.gravity = Vector2(0, 900)
		_spray.initial_velocity_min = 10
		_spray.initial_velocity_max = 90
		_spray.scale_amount_min = .04
		_spray.scale_amount_max = .17
		_spray.emitting = false
		add_child(_spray)
	add_child(_dog)
	Sfx.play_file("res://sfx/dogs/terrier_%d.wav" % randi_range(1, 2))
	_sound = AudioStreamPlayer.new()
	_sound.stream = preload("res://sfx/dogs/trickle.wav")
	add_child(_sound)
	# hop out
	var full := SIZE / _dog.texture.get_width()
	var tw := create_tween()
	_dog.position.y = 40
	tw.tween_property(_dog, "scale", Vector2(_flip * full * .85, full * 1.2), .16).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	tw.parallel().tween_property(_dog, "position:y", -70.0, .2).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	tw.tween_property(_dog, "position:y", 0.0, .13).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	tw.tween_property(_dog, "scale", Vector2(_flip * full * 1.12, full * .88), .06)
	tw.tween_property(_dog, "scale", Vector2(_flip * full, full), .22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

func _process(dt: float) -> void:
	_age += dt
	var on := _age > lead - .1 and _age < _done
	if on and not _sound.playing and Sfx.on:
		_sound.play()
	if not on and _sound.playing and _age > _done:
		create_tween().tween_property(_sound, "volume_db", -50.0, .15)
	if on:
		_dog.rotation = sin(_age * 34) * .012 # a little tremble of effort
		if sprinkler:
			_dog.scale.x = absf(_dog.scale.y) * cos((_age - lead) * 9) * _flip
	elif _age >= _done and not _left:
		_leave()
	_aim(on)
	queue_redraw()

func _from() -> Vector2:
	return _dog.position + START * Vector2(signf(_dog.scale.x) if absf(_dog.scale.x) > .05 else 1.0, 1)

func _arc(from: Vector2, to: Vector2, bits: int) -> PackedVector2Array:
	var rise := minf(150, 50 + from.distance_to(to) * .22)
	var mid := (from + to) / 2 - Vector2(0, rise)
	var out := PackedVector2Array()
	for i in bits + 1:
		var k := float(i) / bits
		var p := from.lerp(mid, k).lerp(mid.lerp(to, k), k)
		out.append(p + Vector2(sin(_age * 13 - k * 7), cos(_age * 11 - k * 6)) * 5 * k)
	return out

## Swings the end of the stream from one target to the next, arriving right on time.
func _aim(on: bool) -> void:
	_paths = []
	if on:
		var from := _from()
		if sprinkler:
			var reach := clampf((_age - lead) / maxf(.1, _done - lead), 0, 1) * 720 + 90
			for i in 6:
				_paths.append(_arc(from, from + Vector2.from_angle(_age * 5.0 + i * TAU / 6) * reach, 14))
		else:
			var end: Vector2 = from
			var last := [from, lead - .1]
			for t in targets:
				var to: Vector2 = t[0] - position
				if _age < t[1]:
					end = last[0].lerp(to, smoothstep(0, 1, (_age - last[1]) / maxf(.01, t[1] - last[1])))
					break
				last = [to, t[1]]
				end = to
			_paths.append(_arc(from, end, 22))
			if rich:
				var thin := _arc(from, end + Vector2(sin(_age * 9) * 14, cos(_age * 7) * 9), 22)
				for i in thin.size():
					thin[i] += Vector2(0, sin(_age * 16 + i * .8) * 7 * i / thin.size())
				_paths.append(thin)
	for i in _jets.size():
		var l: Line2D = _jets[i]
		l.visible = i < _paths.size()
		if l.visible:
			l.points = _paths[i]
			var far := 0.0
			for n in range(1, _paths[i].size()):
				far += _paths[i][n].distance_to(_paths[i][n - 1])
			l.material.set_shader_parameter("len", maxf(far, 30))
	if _spray:
		_spray.emitting = on
		if on:
			var all := PackedVector2Array()
			for p in _paths:
				all.append_array(p.slice(p.size() / 3))
			_spray.emission_points = all

func _draw() -> void: # the lighter stream
	if rich:
		return
	for p in _paths:
		if p[0].distance_to(p[-1]) < 6:
			continue
		draw_polyline(p, Color(.74, .45, .03, .9), 13, true)
		draw_polyline(p, Color(1, .82, .18), 9, true)
		draw_polyline(p, Color(1, .96, .65), 3, true)
		for i in 5:
			var k: float = fmod(_age * 2.6 + i * .2, 1.0) * (p.size() - 1)
			draw_circle(p[int(k)].lerp(p[mini(int(k) + 1, p.size() - 1)], fmod(k, 1.0)), 7, Color(1, .9, .4), true, -1, true)

## Shake it off, two proud kicks, and away.
func _leave() -> void:
	_left = true
	var full := absf(_dog.scale.y)
	_dog.scale.x = _flip * full
	var away := _flip # he faces right unless flipped
	var tw := create_tween()
	for a in [.09, -.09, .06, 0.0]:
		tw.tween_property(_dog, "rotation", a, .045)
	for i in 2:
		tw.tween_callback(_kick)
		tw.tween_property(_dog, "rotation", .20 * _flip, .08)
		tw.parallel().tween_property(_dog, "position:x", 10.0 * away, .08)
		tw.tween_property(_dog, "rotation", 0.0, .10)
		tw.parallel().tween_property(_dog, "position:x", 0.0, .10)
	tw.tween_method(func(k: float):
		_dog.position = Vector2(k * k * 1500 * away, -absf(sin(k * 17)) * 42)
		_dog.rotation = sin(k * 17) * .09, 0.0, 1.0, .95)
	tw.tween_callback(queue_free)

func _kick() -> void:
	Sfx.play("land", 1.5, -4)
	var p := CPUParticles2D.new()
	p.position = Vector2(-40 * _flip, 145)
	p.one_shot = true
	p.explosiveness = .95
	p.amount = 24 if rich else 12
	p.lifetime = .8
	p.direction = Vector2(-_flip, -.9)
	p.spread = 28
	p.gravity = Vector2(0, 950)
	p.initial_velocity_min = 180
	p.initial_velocity_max = 520
	p.angular_velocity_max = 500
	p.scale_amount_min = 4
	p.scale_amount_max = 11
	var mix := Gradient.new()
	mix.interpolation_mode = Gradient.GRADIENT_INTERPOLATE_CONSTANT
	mix.colors = PackedColorArray([Color("4f9a2e"), Color("7cc043"), Color("5b3a1c")])
	mix.offsets = PackedFloat32Array([0, .4, .75])
	p.color_initial_ramp = mix
	add_child(p)
	p.emitting = true
