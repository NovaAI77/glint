class_name WebPictures
## Choosing pictures in a browser. The browser opens each picture, turns it upright and
## shrinks it, then hands it to the game. Pictures are never uploaded anywhere.
static var _callback: JavaScriptObject # kept here so it isn't freed while the picker is open
static var _then: Callable
static var _say: Callable

const JS := """
window.glintPick = function (many, done) {
	if (window.glintInput) window.glintInput.remove();
	const input = window.glintInput = document.createElement('input');
	input.type = 'file';
	input.accept = 'image/*';
	input.multiple = many;
	input.style.cssText = 'position:fixed;left:0;top:0;width:1px;height:1px;opacity:0';
	document.body.appendChild(input);
	input.addEventListener('change', async () => {
		const out = [], bad = [];
		for (const file of Array.from(input.files).slice(0, 12)) {
			const url = URL.createObjectURL(file);
			try {
				const img = new Image();
				img.src = url;
				await img.decode();
				const k = Math.min(1, 1600 / Math.max(img.naturalWidth, img.naturalHeight));
				const c = document.createElement('canvas');
				c.width = Math.max(1, Math.round(img.naturalWidth * k));
				c.height = Math.max(1, Math.round(img.naturalHeight * k));
				const g = c.getContext('2d');
				g.fillStyle = '#2a0818';
				g.fillRect(0, 0, c.width, c.height);
				g.drawImage(img, 0, 0, c.width, c.height);
				out.push({ name: file.name, data: c.toDataURL('image/jpeg', 0.9).split(',')[1] });
			} catch (e) {
				bad.push(file.name);
			}
			URL.revokeObjectURL(url);
		}
		input.remove();
		done(JSON.stringify({ out: out, bad: bad }));
	});
	input.click();
};
"""

static func choose(many: bool, then: Callable, say: Callable) -> void:
	_then = then
	_say = say
	if _callback == null:
		JavaScriptBridge.eval(JS, true)
		_callback = JavaScriptBridge.create_callback(_got)
	JavaScriptBridge.get_interface("window").glintPick(many, _callback)

static func _got(args: Array) -> void:
	var result = JSON.parse_string(str(args[0]))
	if not result is Dictionary:
		return
	var tmp := OS.get_user_data_dir().path_join("incoming")
	DirAccess.make_dir_recursive_absolute(tmp)
	var paths := PackedStringArray()
	for item in result.out:
		var base: String = str(item.name).get_basename().validate_filename()
		var path := tmp.path_join((base if base != "" else "picture") + ".jpg")
		if path in paths:
			path = tmp.path_join("%s (%d).jpg" % [base, paths.size() + 1])
		var f := FileAccess.open(path, FileAccess.WRITE)
		if f:
			f.store_buffer(Marshalls.base64_to_raw(item.data))
			f.close()
			paths.append(path)
	if not paths.is_empty():
		_then.call(paths)
	for p in paths:
		DirAccess.remove_absolute(p)
	if not result.bad.is_empty():
		_say.call("%s won't open in this browser. Try a JPG or PNG." % ", ".join(result.bad))
