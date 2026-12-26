class_name WeaponTile
extends MenuTile
## Hàng vũ khí phân biệt con trỏ đang xem và trạng thái đã trang bị.

const EQUIPPED_TEXT := "Đang trang bị"

var weapon: WeaponData
var equipped: bool = false
var group_title: String = ""
var _damage_bonus: int = 0
var _art_key: StringName
var _label: String = ""
var _status: String = ""
var _status_width: float = 0.0


func _ready() -> void:
	super()
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	resized.connect(_measure)


func setup(data: WeaponData, is_equipped: bool, title: String, damage_bonus: int = 0) -> void:
	weapon = data
	var texture: Texture2D = data.get_menu_art()
	_art_key = StringName(texture.resource_path.get_file().get_basename()) if texture else &""
	equipped = is_equipped
	group_title = title
	_damage_bonus = damage_bonus
	_measure()
	queue_redraw()


func get_detail() -> DetailEntry:
	var entry := DetailEntry.new()
	entry.title = weapon.display_name
	entry.subtitle = tr(group_title)
	entry.painting = style.folio_art.get(_art_key)
	entry.art_texture = weapon.get_menu_art()
	entry.add_section("", weapon.description)
	entry.stats = weapon.get_stats(_damage_bonus)
	entry.column_stats = true
	if weapon is BowData:
		for stat: Dictionary in entry.stats:
			if stat["label"] == "Năng lượng":
				stat["label"] = "Linh lực"
				stat["value"] = tr("%d / mũi") % weapon.energy_cost
			elif stat["label"] == "Hồi":
				stat["label"] = "Hồi cung"
	if not equipped:
		entry.hint_key = PageTabs.key_name(&"ui_accept")
		entry.hint = tr("Trang bị")
	return entry


func _measure() -> void:
	if not weapon or not style:
		return
	_status = tr(EQUIPPED_TEXT) if equipped else ""
	_status_width = get_theme_default_font().get_string_size(_status, HORIZONTAL_ALIGNMENT_LEFT, -1, style.key_font).x
	var left: float = style.weapon_emblem_radius * 2.0 + style.row_inset * 4.0
	var right: float = style.row_inset + style.heading_gap * 2.0 + _status_width + style.weapon_stamp_size
	_label = _fit(tr(weapon.display_name), style.folio_name_font, maxf(0.0, size.x - left - right))


func _draw_content(rect: Rect2) -> void:
	if not weapon:
		return
	var y: float = rect.get_center().y
	var inset: float = style.row_inset
	var radius: float = maxf(0.0, minf(style.weapon_emblem_radius, y - inset * 0.5))
	var center: Vector2 = Vector2(inset * 2.0 + radius, y)
	var art: Texture2D = weapon.get_menu_art()
	var pen: Color = style.dim.lerp(style.skin.selected, selection_amount)
	var left: float = center.x + radius + inset + style.heading_gap * selection_amount
	style.draw_folio_focus(self, rect, left, style.folio_wash, selection_amount)
	var extent: float = radius * 2.0 * (1.0 + style.art_lift * selection_amount)
	if style.folio_icon.has(_art_key):
		style.draw_folio_icon(self, style.folio_icon[_art_key], center, extent, selection_amount)
	else:
		_draw_emblem(art, center, extent, Color.WHITE if art else style.ink, weapon.display_name)
	var font: Font = style.skin.heading_font()
	var name_size: int = style.folio_name_font
	var name_y: float = y + (font.get_ascent(name_size) - font.get_descent(name_size)) * 0.5
	draw_string(font, Vector2(left, name_y).round(), _label, HORIZONTAL_ALIGNMENT_LEFT, -1, name_size, pen)
	if equipped:
		var small: Font = get_theme_default_font()
		var status_y: float = y + (small.get_ascent(style.key_font) - small.get_descent(style.key_font)) * 0.5
		var x: float = rect.end.x - inset - style.weapon_stamp_size - style.heading_gap
		draw_string(small, Vector2(x - _status_width, status_y).round(), _status, HORIZONTAL_ALIGNMENT_LEFT, -1, style.key_font, style.dim)
		var stamp: Vector2 = Vector2.ONE * style.weapon_stamp_size * (1.0 + style.stamp_punch * _flash * _flash)
		var at: Vector2 = Vector2(rect.end.x - inset - style.weapon_stamp_size * 0.5, y)
		draw_texture_rect(style.skin.seal, Rect2(at - stamp * 0.5, stamp), false)


func flash() -> void:
	_restart_fx()
	_fx_tween.tween_method(_set_flash, 1.0, 0.0, style.stamp_time).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)


func _draw_flash(rect: Rect2, amount: float) -> void:
	if equipped:
		var at: Vector2 = Vector2(rect.end.x - style.row_inset - style.weapon_stamp_size * 0.5, rect.get_center().y)
		var radius: float = style.weapon_stamp_size * (0.5 + style.stamp_punch * (1.0 - amount))
		style.draw_ink_ring(self, at, radius, Color(style.ink, amount))


func _draw_brackets(_rect: Rect2, _color: Color) -> void:
	# Nét son chỉ hàng đang xem, con dấu chỉ vũ khí đang dùng.
	pass


## Cắt tên dài cho vừa ô (thêm "…"): chỉ chạy khi vẽ lại ô, không chạy mỗi frame
func _fit(text: String, font_size: int, width: float) -> String:
	var font: Font = style.skin.heading_font()
	if font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x <= width:
		return text
	var cut := text.length()
	while cut > 1 and font.get_string_size(text.left(cut) + "…", HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x > width:
		cut -= 1
	return text.left(cut) + "…"
