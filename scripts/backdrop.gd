class_name Backdrop
extends Control
## The picture or video behind the game. It holds still during play (the lights and smoke
## on top do the moving) and slowly moves in once a level is won. Videos loop,
## and changing from one to the next is a soft fade.
var reveal := 0.0            # 0 while playing, 1 when the level is won and the picture is on show
var alpha := 1.0             # 0 hides it (Reveal keeps the picture under the tiles)
var dim := .72               # brightness while playing
var index := 0
var _key := ""
var _slides: Array[Control] = []
var _slow := 0.0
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
		s = t
	s.mouse_filter = MOUSE_FILTER_IGNORE
	s.set_meta("focus", Packs.backdrop_focus(index))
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
	modulate = Color(light, light * lerpf(.94, 1, reveal), light * lerpf(.97, 1, reveal), alpha)
	visible = alpha > .01
	_push = clampf(_push + dt * .014 * reveal, 0, .12) if reveal > .5 else move_toward(_push, 0, dt * .15)
	for s in get_children():
		var pic := Vector2(16, 9)
		if s is TextureRect and s.texture:
			pic = s.texture.get_size()
		elif s is VideoStreamPlayer and s.get_video_texture() and s.get_video_texture().get_width() > 0:
			pic = s.get_video_texture().get_size()
		var zoom := 1.0 + _push
		s.size = pic * maxf(size.x / pic.x, size.y / pic.y) * zoom
		s.position = Vector2(clampf(size.x / 2 - s.size.x * s.get_meta("focus"), size.x - s.size.x, 0), (size.y - s.size.y) / 2)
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
	# If this PC can't keep up, hold the frame like a still.
	_slow = _slow + dt if Engine.get_frames_per_second() < 35 else 0.0
	if _slow > 6.0:
		v.paused = true
