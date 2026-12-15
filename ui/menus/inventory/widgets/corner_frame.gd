class_name CornerFrame
extends Control
## Nền đứng yên suốt lượt đổi trang, dùng chung giấy với các màn khác.

var _style: InventoryStyle


func configure(style: InventoryStyle) -> void:
	_style = style
	queue_redraw()


func _draw() -> void:
	if not _style or size.x <= 0.0 or size.y <= 0.0:
		return
	var skin: UiSkin = _style.skin
	var sheet: Rect2 = Rect2(Vector2.ZERO, size)
	draw_style_box(skin.paper_box(true), sheet)
	if skin.landscape:
		var source: Vector2 = skin.landscape.get_size()
		var crop: Vector2 = size / maxf(size.x / source.x, size.y / source.y)
		draw_texture_rect_region(skin.landscape, sheet, Rect2((source - crop) * 0.5, crop),
			Color(Color.WHITE, _style.landscape_alpha))
	var margin: float = minf(skin.inset, size.y * skin.inset_limit)
	var corner: float = minf(skin.corner_extent, size.y * skin.corner_limit)
	for i: int in 4:
		var mirror: Vector2 = Vector2(-1.0 if i % 2 else 1.0, -1.0 if i >= 2 else 1.0)
		draw_set_transform(size * 0.5 - (size * 0.5 - Vector2.ONE * margin) * mirror, 0.0, mirror)
		draw_texture_rect(skin.corner, Rect2(Vector2.ZERO, Vector2.ONE * corner), false, Color(skin.light, skin.frame_opacity))
	draw_set_transform(Vector2.ZERO)
	var extent: Vector2 = Vector2(size.x - corner * 2.0, skin.divider_extent.y)
	for i: int in 2:
		var y: float = _style.rule_insets.x if i == 0 else size.y - _style.rule_insets.y
		draw_texture_rect(skin.divider, Rect2(Vector2(size.x * 0.5, y) - extent * 0.5, extent), false, _style.ornament)
	var stamp: Vector2 = Vector2.ONE * skin.seal_extent
	draw_set_transform(Vector2(size.x - corner - stamp.x, size.y - _style.rule_insets.y * 0.5), skin.seal_tilt)
	draw_texture_rect(skin.seal, Rect2(-stamp * 0.5, stamp), false)
