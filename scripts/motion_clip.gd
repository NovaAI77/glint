class_name MotionClip
extends Resource
## A silent video stored as a run of JPEG pictures (a Motion JPEG .avi).
## Every frame stands on its own, so there is nothing to smear, block up or go green.
var path := ""
var fps := 24.0
var frames: Array[Vector2i] = [] # where each frame starts in the file, and its size

static func open(file: String) -> MotionClip:
	var f := FileAccess.open(file, FileAccess.READ)
	if f == null or f.get_length() < 300 or f.get_buffer(4).get_string_from_ascii() != "RIFF":
		return null
	var c := MotionClip.new()
	c.path = file
	f.seek(32)
	c.fps = clampf(1000000.0 / maxi(1, f.get_32()), 1, 60)
	var at := 12
	var movi := 0
	while at + 8 < f.get_length(): # walk the file's sections to the frames and their index
		f.seek(at)
		var id := f.get_buffer(4).get_string_from_ascii()
		var size := f.get_32()
		if id == "LIST" and f.get_buffer(4).get_string_from_ascii() == "movi":
			movi = at + 8
		elif id == "idx1":
			var table := f.get_buffer(size)
			for i in range(0, table.size() - 15, 16):
				var length := table.decode_u32(i + 12)
				if table[i + 2] == 0x64 and length > 0: # "dc" or "db": a picture
					c.frames.append(Vector2i(movi + table.decode_u32(i + 8) + 8, length))
			break
		at += 8 + size + (size & 1)
	return c if c.frames.size() > 1 else null

func length() -> float:
	return frames.size() / fps
