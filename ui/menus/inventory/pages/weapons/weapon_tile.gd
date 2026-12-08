class_name WeaponTile
extends MenuTile
## Hàng vũ khí phân biệt con trỏ đang xem và trạng thái đã trang bị.

const EQUIPPED_TEXT := "Đang trang bị"

var weapon: WeaponData
var equipped: bool = false
var group_title: String = ""
var _damage_bonus: int = 0


func _ready() -> void:
	super()
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR


func setup(data: WeaponData, is_equipped: bool, title: String, damage_bonus: int = 0) -> void:
	weapon = data
	equipped = is_equipped
	group_title = title
	_damage_bonus = damage_bonus
	queue_redraw()


func get_detail() -> DetailEntry:
	var entry := DetailEntry.new()
	entry.title = weapon.display_name
	entry.subtitle = "%s  ·  %s" % [tr(group_title), tr(EQUIPPED_TEXT)] if equipped else tr(group_title)
	entry.art_texture = weapon.get_menu_art()
	entry.add_section("", weapon.description)
	entry.stats = weapon.get_stats(_damage_bonus)
	entry.featured_stat_label = "Sát thương mỗi mũi" if weapon is BowData else "Sát thương mỗi nhát"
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


func _draw_content(rect: Rect2) -> void:
	if weapon == null:
		return
	var active: bool = has_focus()
	if active:
		draw_rect(rect, Color(0.15, 0.19, 0.17, 0.93))
	else:
		draw_line(rect.position, Vector2(rect.end.x, rect.position.y), Color(style.tile_border, 0.38), 1.0)
	var center_y: float = rect.get_center().y
	var art: Texture2D = weapon.get_menu_art()
	_draw_emblem(art, Vector2(39.0, center_y), minf(52.0, rect.size.y - 8.0),
		Color.WHITE if art else style.ink, weapon.display_name)
	var font: Font = get_theme_default_font()
	var equipped_label: String = tr(EQUIPPED_TEXT)
	var status_size: int = style.key_font
	var status_width: float = font.get_string_size(equipped_label, HORIZONTAL_ALIGNMENT_LEFT, -1, status_size).x
	var name_width: float = maxf(rect.size.x - 94.0 - (status_width + 15.0 if equipped else 0.0), 0.0)
	var name_size: int = style.body_font + 2
	var name_y: float = center_y + (font.get_ascent(name_size) - font.get_descent(name_size)) * 0.5
	draw_string(font, Vector2(72.0, name_y), _fit(tr(weapon.display_name), name_size, name_width),
		HORIZONTAL_ALIGNMENT_LEFT, name_width, name_size, style.ink)
	if equipped:
		var status_y: float = center_y + (font.get_ascent(status_size) - font.get_descent(status_size)) * 0.5
		draw_string(font, Vector2(rect.end.x - status_width - 17.0, status_y), equipped_label,
			HORIZONTAL_ALIGNMENT_LEFT, -1, status_size, style.dim)


func _draw_brackets(_rect: Rect2, _color: Color) -> void:
	# Màn inventory vẽ một vạch chọn ở mép hàng.
	pass


## Cắt tên dài cho vừa ô (thêm "…"): chỉ chạy khi vẽ lại ô, không chạy mỗi frame
func _fit(text: String, font_size: int, width: float) -> String:
	var font := get_theme_default_font()
	if font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x <= width:
		return text
	var cut := text.length()
	while cut > 1 and font.get_string_size(text.left(cut) + "…", HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x > width:
		cut -= 1
	return text.left(cut) + "…"
