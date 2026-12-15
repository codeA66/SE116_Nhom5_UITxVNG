class_name ItemTile
extends MenuTile
## Ô một vật phẩm: biểu tượng (chưa có hình thì hình thoi + chữ cái đầu) và số lượng ở góc.

const CATEGORY_NAMES: PackedStringArray = ["Vật liệu nâng cấp", "Chìa khóa", "Vật sưu tầm", "Dụng cụ"]

var item: ItemData
var count: int = 0


func setup(data: ItemData, amount: int) -> void:
	item = data
	count = amount
	queue_redraw()


func get_detail() -> DetailEntry:
	var entry := DetailEntry.new()
	entry.title = item.display_name
	var category := CATEGORY_NAMES[item.category] if item.category < CATEGORY_NAMES.size() else ""
	entry.subtitle = tr(category) if not item.owned_flag.is_empty() else tr("%s  ·  Đang có %d") % [tr(category), count]
	entry.art_texture = item.icon
	entry.add_section("", item.description)
	entry.lore = item.lore
	return entry


func _draw_content(rect: Rect2) -> void:
	if item == null:
		return
	if style.item_tile_box:
		draw_rect(rect, style.tile_fill)
		draw_rect(rect, style.tile_border, false, 1.0)
	var side: float = minf(rect.size.x, rect.size.y)
	var center: Vector2 = rect.get_center()
	var radius: float = side * style.ring_ratio
	var pen: Color = style.dim.lerp(style.ink, selection_amount)
	draw_arc(center, radius, 0.0, TAU, 48, Color(style.ornament, 0.32), 1.0, true)
	if selection_amount > 0.0:
		style.draw_ink_ring(self, center, radius * lerpf(1.13, 1.0, selection_amount), Color(pen, selection_amount))
	var extent: float = side * style.icon_ratio * lerpf(1.0, style.focus_scale, selection_amount)
	if item.icon:
		_draw_emblem(item.icon, center, extent, Color.WHITE, item.display_name)
	else:
		_draw_centered_text(tr(item.display_name).left(1), center, style.title_font, pen)
	if item.owned_flag.is_empty() and count > 1:
		var font: Font = get_theme_default_font()
		var text: String = "×%d" % count
		var width: float = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, style.item_count_font).x
		var at: Vector2 = rect.end - Vector2(width + style.heading_gap * 0.5, style.heading_gap * 0.5)
		draw_string_outline(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, style.item_count_font, 4, style.skin.night)
		draw_string(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, style.item_count_font, style.ink)


func _draw_brackets(_rect: Rect2, _color: Color) -> void:
	# Vòng bút bao biểu tượng đã đánh dấu vị trí chọn.
	pass
