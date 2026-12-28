class_name Pop
extends Node2D
## A cleared tile burning away into light.
const LIFE := .46
const ROOM := 2.6
var _tex: Texture2D
var _age := 0.0

func setup(tex: Texture2D, rim: Color) -> void:
	_tex = tex
	z_index = 5
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/pop.gdshader")
	m.set_shader_parameter("rim", rim)
	m.set_shader_parameter("seed", randf() * 10)
	m.set_shader_parameter("room", ROOM)
	m.set_shader_parameter("taps", 4 if UI.phone() else 7)
	material = m

func _process(dt: float) -> void:
	_age += dt
	if _age >= LIFE:
		queue_free()
		return
	material.set_shader_parameter("k", _age / LIFE)

func _draw() -> void:
	var q := Tile.QUAD * ROOM
	draw_texture_rect(_tex, Rect2(-q / 2, -q / 2, q, q), false)
