class_name Confetti
extends Node2D
## Paper that flips and sways as it falls.
var tones: Array = []
var _bits: Array = []
var _age := 0.0
const LIFE := 6.0

func _ready() -> void:
	top_level = true
	z_index = 7
	var view := get_viewport_rect().size
	for i in (60 if UI.phone() else 150):
		var near := randf()
		_bits.append({"at": Vector2(randf() * view.x, -20 - randf() * view.y * .8), "fall": lerpf(190, 430, near), "size": lerpf(6, 13, near),
				"sway": randf_range(14, 46), "pace": randf_range(1.6, 3.4), "flip": randf_range(4, 9), "turn": randf() * TAU,
				"spin": randf_range(-1.6, 1.6), "off": randf() * TAU, "c": tones.pick_random()})

func _process(dt: float) -> void:
	_age += dt
	if _age > LIFE:
		queue_free()
	queue_redraw()

func _draw() -> void:
	var a := 1 - smoothstep(LIFE - 1.2, LIFE, _age)
	for b in _bits:
		var face := cos(_age * b.flip + b.off)
		var at: Vector2 = b.at + Vector2(sin(_age * b.pace + b.off) * b.sway, _age * b.fall)
		draw_set_transform(at, b.turn + _age * b.spin, Vector2(1, maxf(absf(face), .07)))
		var lit: float = .55 + .45 * absf(face) + (.5 if face > .93 else 0.0) # catches the light when it's flat on
		draw_rect(Rect2(-b.size, -b.size * .6, b.size * 2, b.size * 1.2), Color(b.c.r * lit, b.c.g * lit, b.c.b * lit, a), true, -1, true)
