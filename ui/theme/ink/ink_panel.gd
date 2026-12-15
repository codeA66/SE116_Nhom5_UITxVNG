class_name InkPanel
extends Control
## Giấy và nét góc dùng chung. Không thay đổi vùng nhận chuột của các nút bên trên.

enum Kind { PANEL, DIVIDER, UNDERLINE, SIGNATURE }

@export_group("Trình bày")
@export var skin: UiSkin = preload("res://resources/ui/skins/ink.tres")
@export var kind: Kind = Kind.PANEL
@export var modal: bool = false
@export var stamped: bool = false
var reveal: float = 1.0:
	set(value):
		reveal = clampf(value, 0.0, 1.0)
		queue_redraw()


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _draw() -> void:
	if size.x <= 0.0 or size.y <= 0.0:
		return
	var dark: bool = modal and skin.use_dark_modal
	var pen: Color = skin.light if dark else skin.ink
	match kind:
		Kind.PANEL:
			draw_style_box(skin.paper_box(dark), Rect2(Vector2.ZERO, size))
			if stamped and skin.landscape:
				var image_size: Vector2 = skin.landscape.get_size()
				var ratio: float = maxf(size.x / image_size.x, size.y / image_size.y)
				var crop: Rect2 = Rect2((image_size - size / ratio) * 0.5, size / ratio)
				draw_texture_rect_region(skin.landscape, Rect2(Vector2.ZERO, size), crop, Color(Color.WHITE, skin.landscape_opacity))
			var short_side: float = minf(size.x, size.y)
			var margin: float = minf(skin.inset, short_side * skin.inset_limit)
			var side: float = minf(skin.corner_extent, short_side * skin.corner_limit)
			_frame(Color(pen, skin.frame_opacity), margin, side)
			if stamped:
				var extent: float = skin.seal_extent
				_stamp(Vector2(size.x - margin - side - extent * 0.5, margin + extent))
		Kind.UNDERLINE:
			_line(skin.underline, skin.title_stroke, skin.light, false)
		Kind.DIVIDER:
			_line(skin.divider, skin.divider_extent, skin.modal_rule_color if modal and not dark else pen, true)
		Kind.SIGNATURE:
			_stamp(size * 0.5)


func _line(texture: Texture2D, extent: Vector2, tint: Color, centered: bool) -> void:
	if reveal <= 0.0:
		return
	var width: float = minf(extent.x, size.x)
	var start: float = (1.0 - reveal) * 0.5 if centered else 0.0
	var at: Vector2 = (size - Vector2(width, extent.y)) * 0.5
	var dest: Rect2 = Rect2(at + Vector2.RIGHT * width * start, Vector2(width * reveal, extent.y))
	var src: Rect2 = Rect2(texture.get_width() * start, 0, texture.get_width() * reveal, texture.get_height())
	draw_texture_rect_region(texture, dest, src, tint)


func _stamp(center: Vector2) -> void:
	var extent: Vector2 = Vector2.ONE * skin.seal_extent
	draw_set_transform(center, skin.seal_tilt)
	draw_texture_rect(skin.seal, Rect2(-extent * 0.5, extent), false)
	draw_set_transform(Vector2.ZERO)


func _frame(tint: Color, margin: float, side: float) -> void:
	var bounds: Rect2 = Rect2(Vector2.ZERO, size).grow(-margin)
	var source: Rect2 = Rect2(Vector2.ZERO, skin.edge.get_size()).grow(-skin.texture_padding)
	if not source.has_area():
		return
	for i: int in 4:
		var corner: Vector2 = bounds.position
		if i == 1 or i == 2:
			corner.x = bounds.end.x
		if i >= 2:
			corner.y = bounds.end.y
		var mirror: Vector2 = Vector2(-1.0 if i == 1 or i == 2 else 1.0, -1.0 if i >= 2 else 1.0)
		draw_set_transform(corner, 0.0, mirror)
		draw_texture_rect(skin.corner, Rect2(Vector2.ZERO, Vector2.ONE * side), false, tint)
		draw_set_transform(corner, i * PI * 0.5)
		var span: float = bounds.size.x if i % 2 == 0 else bounds.size.y
		var x: float = side
		while x < span - side:
			var length: float = minf(source.size.x, span - side - x)
			var piece: Rect2 = Rect2(source.position, Vector2(length, source.size.y))
			draw_texture_rect_region(skin.edge, Rect2(x, side * skin.edge_offset, length, skin.edge_height), piece, tint)
			x += length
	draw_set_transform(Vector2.ZERO)
