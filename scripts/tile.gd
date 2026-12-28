class_name Tile
extends Node2D
## One picture on the board.
const QUAD := 116.0
var type := 0

func setup(t: int, mat: Material) -> void:
	type = t
	material = mat
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	queue_redraw()

func _draw() -> void:
	draw_texture_rect(Packs.texture(type), Rect2(-QUAD / 2, -QUAD / 2, QUAD, QUAD), false)
