class_name ElementCard
extends MenuTile
## Thẻ đứng của một nguyên tố đã mở: huy hiệu mực mang màu nguyên tố, tên kỹ năng cấp hiện tại, chấm cấp.
## Không có hộp nền như ô bùa (bật lại bằng style.element_card_box). Chỉ để xem, không có thao tác.
## Chi tiết chỉ nói về cấp đang có: không lộ tên / mô tả cấp sau.

## Huy hiệu nằm ở phần trên thẻ (tỉ lệ chiều cao thẻ tính tới tâm)
const EMBLEM_Y_RATIO: float = 0.36
## Khoảng cách giữa hai chấm cấp, tính theo cỡ chấm
const PIP_GAP_SCALE: float = 2.6

var element: ElementData
var level: int = 0
var max_level: int = 1


func setup(data: ElementData) -> void:
	element = data
	var ability := data.ability
	level = GameState.get_ability_level(ability) if ability else 0
	max_level = ability.get_max_level() if ability else 1
	queue_redraw()


func get_detail() -> DetailEntry:
	var entry := DetailEntry.new()
	var ability := element.ability
	entry.title = ability.get_level_name(level)
	entry.subtitle = tr("Nguyên tố %s  ·  Cấp %d") % [tr(element.display_name), level]
	entry.accent = element.color
	entry.art_ability = ability
	entry.art_texture = element.icon
	entry.level = level
	entry.max_level = max_level
	entry.add_section("", ability.get_level_description(level))
	return entry


func _draw_content(rect: Rect2) -> void:
	if element == null:
		return
	if style.element_card_box:
		draw_rect(rect, style.tile_fill)
		draw_rect(rect, style.tile_border, false, 1.0)
	var center: Vector2 = Vector2(rect.get_center().x, rect.size.y * EMBLEM_Y_RATIO)
	var radius: float = _emblem_radius(rect.size)
	var tint: Color = element.color
	var pen: Color = style.dim.lerp(style.ink, selection_amount)
	var ring: float = radius * lerpf(1.0, style.focus_scale, selection_amount)
	draw_circle(center, radius, Color(style.skin.night, 0.62), true, -1.0, true)
	style.draw_ink_ring(self, center, ring, Color(tint, lerpf(0.5, 1.0, selection_amount)))
	_draw_emblem(element.icon, center, ring * style.icon_ratio * 2.0, tint, element.display_name)
	var name_at: Vector2 = center + Vector2.DOWN * (radius + style.selection_stroke.y)
	var extent: Vector2 = style.selection_stroke.min(rect.size)
	style.draw_swipe(self, name_at, extent, selection_amount)
	var title: String = tr(element.ability.get_level_name(level)) if element.ability else tr(element.display_name)
	_draw_centered_text(title, name_at, style.body_font, pen, rect.size.x)
	_draw_level_pips(name_at + Vector2.DOWN * (extent.y * 0.5 + style.heading_gap))


func _emblem_radius(bounds: Vector2) -> float:
	var limit: float = minf(bounds.y * EMBLEM_Y_RATIO, bounds.x * 0.5)
	return clampf(style.element_emblem_radius, 0.0, limit / (1.0 + style.element_swell))


func _draw_brackets(_rect: Rect2, _color: Color) -> void:
	# Thẻ có màu nguyên tố và nét chọn ở tên kỹ năng.
	pass


func _draw_level_pips(center: Vector2) -> void:
	var gap := style.level_gem_size * PIP_GAP_SCALE
	var start := center.x - gap * float(max_level - 1) * 0.5
	for index in max_level:
		var state := LevelGem.GemState.CURRENT if index == level - 1 else (LevelGem.GemState.OWNED if index < level else LevelGem.GemState.LOCKED)
		LevelGem.draw_gem(self, Vector2(start + gap * index, center.y), style.level_gem_size, state, element.color, style.faint)


## Một vệt mực nở khi nhận cấp mới, không che tên hay ô bên cạnh.
func _draw_flash(rect: Rect2, amount: float) -> void:
	if element == null:
		return
	var center: Vector2 = Vector2(rect.get_center().x, rect.size.y * EMBLEM_Y_RATIO)
	var radius: float = _emblem_radius(rect.size)
	var spread: float = style.element_swell * (1.0 - amount)
	style.draw_ink_ring(self, center, radius * (1.0 + spread), Color(element.color, amount))
