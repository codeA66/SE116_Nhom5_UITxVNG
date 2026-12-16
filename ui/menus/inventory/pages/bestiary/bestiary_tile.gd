class_name BestiaryTile
extends MenuTile
## Ô một loài trong Sổ Quái Vật. Đã hạ: ảnh (chưa có ảnh thì chữ cái đầu) và chấm "mới" tới khi mở xem.
## Chưa hạ: bóng mực của ảnh (chưa có ảnh thì vòng tối và dấu "?"), chi tiết không lộ tên hay truyện.

## Chữ hiện thay tên khi chưa hạ
const UNKNOWN_NAME := "???"

## Viền ô boss; vòng kép cho thủ lĩnh và linh thú
@export var boss_ring_color: Color = Color(0.76, 0.27, 0.23, 0.85)
@export var new_mark_color: Color = Color(0.76, 0.27, 0.23)
## Bán kính chấm "mới" so với cạnh ô
@export_range(0.01, 0.2) var new_mark_ratio: float = 0.055
## Độ đậm bóng mực của loài chưa hạ
@export_range(0.0, 1.0) var silhouette_alpha: float = 0.85

var entry: BestiaryEntryData
var region: BestiaryRegion
var kills: int = 0
var is_new: bool = false

var _revealed: bool = false


func setup(data: BestiaryEntryData, owner_region: BestiaryRegion, kill_count: int, unseen: bool, preview: bool) -> void:
	entry = data
	region = owner_region
	kills = kill_count
	_revealed = preview or kills > 0
	is_new = unseen and kill_count > 0
	queue_redraw()


## Đã mở xem: tắt chấm "mới" (trang gọi khi ô được chọn)
func mark_seen() -> void:
	if not is_new:
		return
	is_new = false
	queue_redraw()


func get_detail() -> DetailEntry:
	var detail := DetailEntry.new()
	var place: String = tr(region.display_name) if region else ""
	detail.subtitle = "%s  ·  %s" % [tr(entry.get_category_name()), place] if not place.is_empty() else tr(entry.get_category_name())
	detail.art_texture = entry.portrait
	if not _revealed:
		detail.title = UNKNOWN_NAME
		# Ảnh nhân màu đen = bóng mực, không lộ màu loài chưa gặp
		detail.accent = Color(0.0, 0.0, 0.0, silhouette_alpha)
		detail.add_section("", "Hạ con quái này để mở trang.")
		return detail
	detail.title = entry.display_name
	detail.stats.append({"label": "Đã hạ", "value": str(kills)})
	detail.add_section("Truyện", entry.story)
	detail.add_section("Ghi chép của Cáo", entry.fox_note)
	return detail


func _draw_content(rect: Rect2) -> void:
	if entry == null:
		return
	var side: float = minf(rect.size.x, rect.size.y)
	var center: Vector2 = rect.get_center()
	var radius: float = side * style.ring_ratio
	var pen: Color = style.dim.lerp(style.ink, selection_amount)
	var boss: bool = entry.category == BestiaryEntryData.Category.BOSS
	draw_arc(center, radius, 0.0, TAU, 48, boss_ring_color if boss else Color(style.ornament, 0.32), 2.0 if boss else 1.0, true)
	if entry.category == BestiaryEntryData.Category.LEADER or entry.category == BestiaryEntryData.Category.BEAST:
		draw_arc(center, radius + side * 0.04, 0.0, TAU, 48, Color(style.ornament, 0.18), 1.0, true)
	if selection_amount > 0.0:
		style.draw_ink_ring(self, center, radius * lerpf(1.13, 1.0, selection_amount), Color(pen, selection_amount))
	var extent: float = side * style.icon_ratio * lerpf(1.0, style.focus_scale, selection_amount)
	if not _revealed:
		_draw_locked(center, radius, extent)
	elif entry.portrait:
		_draw_emblem(entry.portrait, center, extent, Color.WHITE, entry.display_name)
	else:
		_draw_centered_text(tr(entry.display_name).left(1).to_upper(), center, style.title_font, pen)
	if is_new:
		var dot: float = side * new_mark_ratio
		var at: Vector2 = center + Vector2(radius, -radius) * 0.78
		draw_circle(at, dot + 2.0, style.skin.night)
		draw_circle(at, dot, new_mark_color)


func _draw_locked(center: Vector2, radius: float, extent: float) -> void:
	if entry.portrait:
		_draw_emblem(entry.portrait, center, extent, Color(0.0, 0.0, 0.0, silhouette_alpha), "")
		return
	draw_circle(center, radius * 0.82, Color(0.0, 0.0, 0.0, silhouette_alpha * 0.6))
	_draw_centered_text("?", center, style.title_font, Color(style.dim, 0.6))


func _draw_brackets(_rect: Rect2, _color: Color) -> void:
	# Vòng bút quanh ô đã đánh dấu vị trí chọn.
	pass
