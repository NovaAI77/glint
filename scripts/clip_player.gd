class_name ClipPlayer
extends TextureRect
## Plays a MotionClip. Pictures are unpacked on another thread, so the game stays smooth.
var clip: MotionClip
var paused := false
var time := 0.0
var _file: FileAccess
var _task := -1
var _shown := -1
var _loading := -1
var _next: Image

func setup(c: MotionClip) -> void:
	clip = c
	_file = FileAccess.open(c.path, FileAccess.READ)
	expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	stretch_mode = TextureRect.STRETCH_SCALE
	_unpack(0) # have the first picture ready straight away
	texture = ImageTexture.create_from_image(_next)
	_shown = 0

func _unpack(i: int) -> void:
	_file.seek(clip.frames[i].x)
	var img := Image.new()
	if img.load_jpg_from_buffer(_file.get_buffer(clip.frames[i].y)) == OK:
		_next = img
	elif _next == null:
		_next = Image.create_empty(16, 9, false, Image.FORMAT_RGB8)

func _process(dt: float) -> void:
	if paused or not is_visible_in_tree():
		return
	time = fmod(time + dt, clip.length())
	if _task >= 0:
		if not WorkerThreadPool.is_task_completed(_task):
			return
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1
		_shown = _loading
		if texture.get_size() == Vector2(_next.get_size()) and texture.get_format() == _next.get_format():
			texture.update(_next)
		else:
			texture = ImageTexture.create_from_image(_next)
	var want := mini(int(time * clip.fps), clip.frames.size() - 1)
	if want != _shown:
		_loading = want
		_task = WorkerThreadPool.add_task(_unpack.bind(want))

func _exit_tree() -> void:
	if _task >= 0:
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1
