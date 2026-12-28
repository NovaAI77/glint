class_name Backdrop
extends Control
## The picture or video behind the game. Stills drift and zoom, videos loop,
## and changing from one to the next is a soft fade.
var energy := 0.0            # rises with combos and nudges the zoom
var reveal := 0.0            # 0 while playing, 1 when the level is won and the picture is on show
var dim := .72               # brightness while playing
var index := 0
var _key := ""
var _slides: Array[Control] = []
var _slow := 0.0
var _cam := Vector2.ZERO
var _push := 0.0            # slow move in while the picture is on show

func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	clip_contents = true

## Shows background number i (they go round and round). Does nothing if it's already up.
func show_index(i: int, fade := 1.2) -> void:
	index = i
	var key := Packs.backdrop_key(i)
	if key == _key and not _slides.is_empty():
		return
	_key = key
	_add(Packs.backdrop(i), fade)

func _add(res: Resource, fade: float) -> void:
	var s: Control
	if res is VideoStream:
		var v := VideoStreamPlayer.new()
		v.stream = res
		v.expand = true
		v.volume_db = -80
		v.loop = true
		s = v
	elif res is MotionClip:
		var c := ClipPlayer.new()
		c.setup(res)
		s = c
	else:
		var t := TextureRect.new()
		t.texture = res
		t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		t.stretch_mode = TextureRect.STRETCH_SCALE
		t.material = ShaderMaterial.new()
		t.material.shader = preload("res://shaders/room.gdshader")
		# Rooms take a strong effect. People would look bent, so own pictures get less.
		t.material.set_shader_parameter("depth", .055 if _key.begins_with("res://") else .02)
		s = t
	s.mouse_filter = MOUSE_FILTER_IGNORE
	s.set_meta("born", randf() * 40.0)
	add_child(s)
	if s is VideoStreamPlayer:
		s.play()
	var old := _slides.duplicate()
	_slides = [s]
	if old.is_empty() or fade <= 0:
		for o in old:
			o.queue_free()
		return
	s.modulate.a = 0
	var tw := create_tween()
	tw.tween_property(s, "modulate:a", 1.0, fade)
	tw.tween_callback(func():
		for o in old:
			if is_instance_valid(o):
				o.queue_free())

func _process(dt: float) -> void:
	var light := lerpf(dim, 1.0, reveal)
	self_modulate = Color.WHITE
	modulate = Color(light, light * lerpf(.94, 1, reveal), light * lerpf(.97, 1, reveal))
	_push = clampf(_push + dt * .012, 0, .09) if reveal > .5 else 0.0
	var look := Vector2(sin(Time.get_ticks_msec() * .00031), cos(Time.get_ticks_msec() * .00023) * .5)
	if not UI.phone(): # on a computer the view leans toward the mouse
		look = look * .4 + ((get_local_mouse_position() / size).clamp(Vector2.ZERO, Vector2.ONE) - Vector2(.5, .5)) * 1.3
	_cam = _cam.lerp(look, 1 - exp(-3 * dt))
	for s in get_children():
		if s.material is ShaderMaterial:
			s.material.set_shader_parameter("cam", _cam)
		var pic := Vector2(16, 9)
		if s is TextureRect and s.texture:
			pic = s.texture.get_size()
		elif s is VideoStreamPlayer and s.get_video_texture() and s.get_video_texture().get_width() > 0:
			pic = s.get_video_texture().get_size()
		var still: bool = s.paused if s is ClipPlayer or s is VideoStreamPlayer else true
		s.set_meta("born", s.get_meta("born") + dt)
		var t: float = s.get_meta("born")
		var zoom := 1.0 + energy * .012
		if still:
			zoom += .055 + .045 * sin(t * .16)
		zoom = lerpf(zoom, 1.0 + (.05 + _push if still else _push * .5), reveal)
		s.size = pic * maxf(size.x / pic.x, size.y / pic.y) * zoom
		var spare: Vector2 = s.size - size
		var at := Vector2(.5, .5)
		if still:
			at += Vector2(sin(t * .11), cos(t * .13)) * .35
			if spare.x > size.x * .25: # a wide picture on a tall phone: keep near the middle
				at.x = .5 + sin(t * .11) * .05
		s.position = -spare * at
	_watch_video(dt)

func _watch_video(dt: float) -> void:
	if _slides.is_empty() or not (_slides[0] is VideoStreamPlayer or _slides[0] is ClipPlayer):
		return
	var v := _slides[0]
	if v.paused:
		return
	# Hide the join: just before the end, fade into a fresh start of the same clip.
	var length: float = v.clip.length() if v is ClipPlayer else v.get_stream_length()
	var at: float = v.time if v is ClipPlayer else v.stream_position
	if length > 2.0 and at > length - .7 and v.modulate.a > .95:
		_add(Packs.backdrop(index), .6)
		return
	# If this PC can't keep up, hold the frame and let it drift like a still.
	_slow = _slow + dt if Engine.get_frames_per_second() < 35 else 0.0
	if _slow > 6.0:
		v.paused = true
