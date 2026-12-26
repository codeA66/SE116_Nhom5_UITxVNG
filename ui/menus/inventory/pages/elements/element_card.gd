class_name ElementCard
extends MenuTile
## Một dòng trên trang Nguyên tố. Chỉ tiết lộ kỹ năng ở cấp hiện tại.

const PIP_GAP_SCALE: float = 3.4

var element: ElementData
var level: int = 0
var max_level: int = 1
var _tint: Color


func setup(data: ElementData) -> void:
	element = data
	_tint = style.folio_colors.get(data.id, data.color)
	var ability := data.ability
	level = GameState.get_ability_level(ability) if ability else 0
	max_level = ability.get_max_level() if ability else 1
	queue_redraw()


func get_detail() -> DetailEntry:
	var entry := DetailEntry.new()
	var ability := element.ability
	var name_at_level: String = ability.get_level_name(level)
	entry.title = tr(name_at_level)
	# Tên ghép tự động có hậu tố La Mã, chỉ phần tên gốc có trong từ điển.
	if entry.title == name_at_level and name_at_level.begins_with(ability.display_name + " "):
		entry.title = tr(ability.display_name) + name_at_level.trim_prefix(ability.display_name)
	entry.subtitle = tr("Nguyên tố %s  ·  Cấp %d") % [tr(element.display_name), level]
	entry.accent = _tint
	entry.painting = style.folio_art.get(element.id)
	entry.art_ability = ability
	entry.art_texture = element.icon
	entry.level = level
	entry.max_level = max_level
	entry.add_section("", ability.get_level_description(level))
	return entry


func _draw_content(rect: Rect2) -> void:
	if not element:
		return
	if style.element_card_box:
		draw_rect(rect, style.tile_fill)
		draw_rect(rect, style.tile_border, false, 1.0)
	var radius: float = _radius()
	var center: Vector2 = Vector2(style.row_inset * 2.0 + radius, rect.get_center().y)
	var left: float = center.x + radius + style.row_inset + selection_amount * style.heading_gap
	style.draw_folio_focus(self, rect, left, _tint, selection_amount)
	var extent: float = radius * 2.0 * lerpf(1.0, style.focus_scale, selection_amount)
	if style.folio_icon.has(element.id):
		style.draw_folio_icon(self, style.folio_icon[element.id], center, extent, selection_amount)
	else:
		_draw_emblem(element.icon, center, extent * style.icon_ratio, _tint, element.display_name)
	var font: Font = style.skin.heading_font()
	var h: int = style.folio_name_font
	var baseline: float = center.y + (font.get_ascent(h) - font.get_descent(h)) * 0.5
	var level_width: float = minf(size.x * 0.35, style.selection_stroke.x)
	var x: float = size.x - level_width * 0.5
	var available: float = x - level_width * 0.5 - left
	if available > 0.0:
		draw_string(font, Vector2(left, baseline).round(), tr(element.display_name),
			HORIZONTAL_ALIGNMENT_LEFT, available, h, style.dim.lerp(style.ink, selection_amount))
	_draw_centered_text(tr("Cấp %d / %d") % [level, max_level], Vector2(x, center.y - style.heading_gap),
		style.heading_font, style.ink, level_width)
	var gap: float = minf(style.level_gem_size * PIP_GAP_SCALE, level_width / maxi(max_level, 1))
	for index: int in max_level:
		var state: LevelGem.GemState = LevelGem.GemState.LOCKED
		if index < level:
			state = LevelGem.GemState.CURRENT if index == level - 1 else LevelGem.GemState.OWNED
		var at: Vector2 = Vector2(x + gap * (index - (max_level - 1) * 0.5), center.y + style.heading_gap)
		LevelGem.draw_gem(self, at, minf(style.level_gem_size, gap * 0.4), state, _tint, style.faint)


func _radius() -> float:
	return clampf(style.element_emblem_radius, 0.0, minf(size.y * 0.45, size.x * 0.16))


func _draw_brackets(_rect: Rect2, _color: Color) -> void:
	# Con trỏ nằm ngay trên vệt mực.
	pass


func _draw_flash(rect: Rect2, amount: float) -> void:
	var radius: float = _radius()
	var center: Vector2 = Vector2(style.row_inset * 2.0 + radius, rect.get_center().y)
	style.draw_ink_ring(self, center, radius * (1.0 + style.element_swell * (1.0 - amount)), Color(_tint, amount))
