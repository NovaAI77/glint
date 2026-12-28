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

const ZIP_JS := """
window.glintZip = function (done) {
	if (window.glintInput) window.glintInput.remove();
	const input = window.glintInput = document.createElement('input');
	input.type = 'file';
	input.accept = '.zip,application/zip,application/x-zip-compressed';
	input.style.cssText = 'position:fixed;left:0;top:0;width:1px;height:1px;opacity:0';
	document.body.appendChild(input);
	input.addEventListener('change', async () => {
		const file = input.files[0];
		input.remove();
		if (!file) return;
		if (file.size > 200e6) return done(file.name, null);
		done(file.name, await file.arrayBuffer());
	});
	input.click();
};
"""
static var _zip_callback: JavaScriptObject

static func _choose_zip() -> void:
	if _zip_callback == null:
		JavaScriptBridge.eval(ZIP_JS, true)
		_zip_callback = JavaScriptBridge.create_callback(_got_zip)
	JavaScriptBridge.get_interface("window").glintZip(_zip_callback)

static func _got_zip(args: Array) -> void:
	if args.size() < 2 or args[1] == null:
		_say.call("That pack is too big for the browser. Keep it under 200 MB.")
		return
	var path := str(args[0]).get_file()
	Packs.incoming[path] = JavaScriptBridge.js_buffer_to_packed_byte_array(args[1])
	_then.call(PackedStringArray([path])) # the pictures screen clears it once it's loaded

static func choose(many: bool, then: Callable, say: Callable, zip := false) -> void:
	_then = then
	_say = say
	if zip:
		_choose_zip()
		return
	if _callback == null:
		JavaScriptBridge.eval(JS, true)
		_callback = JavaScriptBridge.create_callback(_got)
	JavaScriptBridge.get_interface("window").glintPick(many, _callback)

static func _got(args: Array) -> void:
	var result = JSON.parse_string(str(args[0]))
	if not result is Dictionary:
		return
	var paths := PackedStringArray()
	for item in result.out:
		var base: String = str(item.name).get_basename().validate_filename()
		var path := "incoming/%d/%s.jpg" % [paths.size(), base if base != "" else "picture"]
		Packs.incoming[path] = Marshalls.base64_to_raw(item.data)
		paths.append(path)
	if not paths.is_empty():
		_then.call(paths)
	Packs.incoming.clear()
	if not result.bad.is_empty():
		_say.call("%s won't open in this browser. Try a JPG or PNG." % ", ".join(result.bad))
