class_name InventoryStyle
extends Resource
## Thông số màn Tab (màu, cỡ chữ, cỡ ô, nhịp hiệu ứng). Chỉnh trong resources/ui/inventory_style.tres, không sửa code.

@export_group("Giấy mực")
@export var skin: UiSkin = preload("res://resources/ui/skins/ink.tres")
@export_range(0.0, 0.3) var landscape_alpha: float = 0.065
@export var rule_insets: Vector2 = Vector2(112, 84)
@export var tab_size: Vector2 = Vector2(204, 62)
@export var tab_label_gap: float = 10.0
@export var action_size: Vector2 = Vector2(260, 52)
@export var stamp_size: float = 25.0
@export var charm_icon_ratio: float = 0.80
@export var charm_focus_width: float = 2.4
@export var charm_lift: float = 54.0
@export var charm_tilt: float = 0.18
@export var charm_punch: float = 0.18
@export var charm_land_time: float = 0.28
@export_range(0.1, 0.7) var turn_out: float = 0.32
@export var open_lift: float = 22.0

@export_group("Màu")
## Chữ / nét chính (ngà), chữ phụ, chữ mờ (lore), nét trang trí
@export var ink: Color = Color(0.94, 0.93, 0.88)
@export var dim: Color = Color(0.62, 0.63, 0.62)
@export var faint: Color = Color(0.45, 0.46, 0.47)
@export var ornament: Color = Color(0.86, 0.84, 0.76, 0.85)
## Nền các ô (trong suốt một phần để lộ cảnh game mờ phía sau)
@export var tile_fill: Color = Color(0.03, 0.035, 0.045, 0.78)
@export var tile_border: Color = Color(0.5, 0.52, 0.52, 0.55)
## Màu báo lỗi / không đủ điều kiện
@export var warning: Color = Color(0.92, 0.45, 0.38)
## Màu "đủ điều kiện" (đủ vật phẩm nâng cấp)
@export var success: Color = Color(0.62, 0.86, 0.66)
## Lớp tối phủ lên cảnh game
@export var backdrop_dim: float = 0.55
## Màu nhấn (vàng ấm như đèn lồng màn hình chính): chỉ dùng cho thứ đang chọn, để màu còn lại dành cho đồ vật
@export var accent: Color = Color(0.96, 0.78, 0.45)
## Cảnh game phía sau mờ cỡ nào (mức mip của ảnh màn hình) và nhạt màu bao nhiêu
@export_range(0.0, 6.0, 0.1) var backdrop_blur: float = 3.0
@export_range(0.0, 1.0, 0.05) var backdrop_desaturate: float = 0.45

@export_group("Nhấn chỉ số")
@export_range(1.0, 14.0) var mark_height: float = 6.0
@export_range(0.0, 12.0) var mark_bleed: float = 4.0
@export var description_colors: Dictionary[StringName, Color] = {
	&"buff": Color.WHITE,
	&"damage": Color.WHITE,
	&"time": Color.WHITE,
}
@export_range(0.0, 2.0, 0.05) var description_embolden: float = 0.5

@export_group("Đầu và chân màn Tab")
## Icon trang trên cùng: cạnh (px), khoảng cách, phần lề trong của hình so với vòng tròn
@export var page_icon_size: float = 38.0
@export var page_icon_gap: float = 18.0
@export_range(0.0, 0.4, 0.01) var page_icon_padding: float = 0.2
## Hiện tên trang trước / sau ở hai bên tiêu đề (tắt khi đã có hàng icon trang)
@export var show_side_page_names: bool = false
## Khoảng cách giữa các cụm phím ở chân màn và giữa ô phím với chữ
@export var footer_gap: int = 28
@export var footer_key_gap: int = 8

@export_group("Cỡ chữ")
@export var title_font: int = 34
@export var tab_font: int = 18
@export var heading_font: int = 16
@export var body_font: int = 18
@export var detail_title_font: int = 30
@export var lore_font: int = 16
@export var key_font: int = 15

@export_group("Kích thước")
## Lề trong của khung trang trí so với mép màn hình (px)
@export var frame_margin: float = 26.0
## Cạnh khung góc hoa văn (px)
@export var corner_size: float = 46.0
@export var detail_width: float = 470.0
@export var element_card_size: Vector2 = Vector2(180, 250)
@export var weapon_socket_size: Vector2 = Vector2(270, 132)
@export var item_tile_size: Vector2 = Vector2(112, 112)
@export var charm_tile_size: Vector2 = Vector2(84, 84)
## Hình minh họa nguyên tố trong bảng chi tiết (cao, px)
@export var detail_art_height: float = 200.0
## Nửa chiều cao viên ngọc cấp trên thẻ nguyên tố / trong lộ trình nâng cấp (px)
@export var level_gem_size: float = 7.5
@export var path_gem_size: float = 9.0
## Biểu tượng vật phẩm cần trong lộ trình nâng cấp (px)
@export var path_icon_size: float = 28.0
## Ô bùa trong hàng "đang đeo"
@export var equipped_tile_size: Vector2 = Vector2(92, 92)
## Số cột lưới bùa
@export var charm_columns: int = 6
## Ô phóng to bấy nhiêu lần khi đang chọn
@export_range(1.0, 1.3, 0.01) var focus_scale: float = 1.08

## Thanh cuộn bảng chi tiết (px)
@export_range(1.0, 12.0, 0.5) var detail_scrollbar_width: float = 3.0

@export_group("Nét chọn và chuyển hình")
@export_range(0.0, 1.0) var stroke_time: float = 0.19
@export_range(0.0, 1.0) var art_time: float = 0.26
@export_range(0.0, 1.0) var stamp_time: float = 0.34
@export_range(0.0, 0.5) var art_lift: float = 0.12
@export_range(0.0, 0.5) var art_tilt: float = 0.09
@export_range(0.0, 1.0) var stamp_punch: float = 0.42
@export_range(0.1, 0.8) var ring_ratio: float = 0.40
@export var selection_stroke: Vector2 = Vector2(188, 46)
@export var item_art_size: Vector2 = Vector2(178, 118)
@export var weapon_detail_width: float = 540.0
@export var weapon_stamp_size: float = 36.0
@export var folio_icon: Dictionary[StringName, Texture2D] = {}
@export var folio_art: Dictionary[StringName, Texture2D] = {}
@export var folio_name_font: int = 29
@export var folio_wash: Color = Color("e4aa68")
@export var folio_pointer: Color = Color("e05134")
@export var folio_colors: Dictionary[StringName, Color] = {&"wind": Color("89d6af"), &"fire": Color("ff9145")}
@export var folio_height: Vector2 = Vector2(228, 264)
@export_range(0.0, 1.0) var figure_rim: float = 0.34
@export_range(0.0, 1.0) var figure_glow: float = 0.06
@export var row_inset: float = 16.0
@export var heading_gap: float = 14.0
@export_range(0.1, 0.95) var icon_ratio: float = 0.62
@export_range(0.0, 1.0) var element_swell: float = 0.36

@export_group("Trang Nguyên tố, Vũ khí, Vật phẩm, Hướng dẫn")
## Vẽ hộp nền + viền quanh thẻ nguyên tố / ô vật phẩm (tắt = chỉ còn hình, không giống ô bùa)
@export var element_card_box: bool = false
@export var item_tile_box: bool = false
## Huy hiệu nguyên tố trên thẻ (bán kính px)
@export var element_emblem_radius: float = 52.0
## Số lượng vật phẩm (cỡ chữ)
@export var item_count_font: int = 22
## Ô vũ khí: cạnh ô, bán kính huy hiệu
@export var weapon_tile_size: Vector2 = Vector2(150, 170)
@export var weapon_emblem_radius: float = 44.0
## Khoảng cách giữa các ô vũ khí và giữa hai nhóm
@export var weapon_tile_gap: int = 16
@export var weapon_group_gap: int = 26
## Vạch vàng bên trái mục hướng dẫn đang chọn (px)
@export var tutorial_marker_width: float = 3.0
@export var tutorial_row_height: float = 52.0

@export_group("Nhịp (giây)")
@export var open_time: float = 0.22
@export var close_time: float = 0.16
## Trang trượt ngang bao nhiêu px khi đổi trang
@export var page_slide: float = 40.0
@export var page_time: float = 0.22
@export var focus_time: float = 0.12
## Bùa bay giữa lưới và hàng đang đeo
@export var charm_fly_time: float = 0.32
## Ô khắc lần lượt sáng lên: khoảng cách giữa hai ô
@export var notch_step_time: float = 0.07
## Ô rung khi không đổi được (giây, biên độ px)
@export var shake_time: float = 0.3
@export var shake_strength: float = 6.0
## Thẻ nguyên tố lóe sáng khi vừa lên cấp
@export var level_flash_time: float = 0.9

@export_group("Trang Bùa")
@export var charm_panel: StyleBox
@export var charm_column_gap: int = 42
@export var charm_detail_width: float = 360.0
@export var charm_art_size: Vector2 = Vector2(144, 112)
@export var charm_title_lines: int = 3
@export var charm_section_gap: int = 10
@export var charm_tile_gap: int = 12
@export var charm_grid_inset: int = 11
@export var charm_notch_radius: float = 7.0
@export var charm_notch_step: float = 24.0
@export var charm_socket_fill: Color = Color("#182229")
@export var charm_socket_edge: Color = Color("#44515a")
@export var charm_preview_color: Color = Color("#e9c986")
@export var charm_border_width: float = 1.5
@export var charm_refusal_hold: float = 1.6
## Vẽ khung hộp (charm_panel) quanh cả trang Bùa. Tắt = chỉ còn nét trang trí góc màn (kiểu Hollow Knight)
@export var charm_body_box: bool = false
## Lưới hiện cả bùa chưa có (ô kín, chấm mờ) để người chơi thấy còn bao nhiêu bùa để đi tìm (kiểu Hollow Knight)
@export var charm_show_undiscovered: bool = true
## Ô khắc vẽ hình tròn (tắt = hình thoi cũ)
@export var charm_round_notches: bool = true
## Ô góc ngoặc vuông quanh bùa đang chọn (tắt = chỉ đổi vòng sáng của huy hiệu)
@export var charm_focus_brackets: bool = false

@export_group("Bùa đang đeo")
## Bùa đang đeo vẽ kiểu treo trên dây (tắt = huy hiệu tròn như lưới, ô trống là vòng mờ, kiểu Hollow Knight)
@export var charm_pendant_equipped: bool = false
@export_range(0.0, 48.0, 1.0, "or_greater") var charm_equipped_gap: float = 14.0
@export_range(0.0, 96.0, 1.0, "or_greater") var charm_empty_width: float = 48.0
@export_range(0.0, 0.3, 0.01) var charm_hanger_y_ratio: float = 0.10
@export_range(0.0, 0.6, 0.01) var charm_pendant_drop_ratio: float = 0.44
@export_range(0.1, 1.0, 0.01) var charm_pendant_icon_ratio: float = 0.76
@export_range(0.0, 12.0, 0.5, "or_greater") var charm_cost_mark_size: float = 2.5
@export_range(0.0, 30.0, 0.5) var charm_pendant_swing_degrees: float = 7.0
@export_range(0.0, 2.0, 0.01, "or_greater") var charm_pendant_settle_time: float = 0.48
@export_range(0, 24) var charm_notch_display_limit: int = 12

@export_group("Văn bản trang Bùa")
@export var charm_capacity_text: String
@export var charm_collection_text: String
@export var charm_empty_slot_text: String
@export var charm_empty_slot_description: String
@export var charm_hidden_text: String
@export var charm_hidden_description: String
@export var charm_cost_text: String
@export var charm_effect_text: String
@export var charm_station_text: String
@export var charm_refusal_text: String
@export var charm_equip_text: String
@export var charm_remove_text: String
@export var charm_equipped_text: String

@export_group("Âm thanh")
## Để trống = chưa có file
@export var sound_open: AudioStream
@export var sound_close: AudioStream
@export var sound_move: AudioStream
@export var sound_confirm: AudioStream
@export var sound_page: AudioStream
@export var sound_error: AudioStream
@export var sound_charm_equip: AudioStream
@export var sound_charm_unequip: AudioStream


## Dịch trước khi gọi. Ghi lại vị trí trong văn bản thuần ngay lúc đổi tag thành BBCode.
func highlight_description(text: String, spans: Array[Vector2i] = []) -> String:
	spans.clear()
	var result: String = ""
	var cursor: int = 0
	var plain: int = 0
	while cursor < text.length():
		var start: int = text.find("[", cursor)
		if start < 0:
			break
		var end: int = text.find("]", start)
		if end < 0:
			break
		var token: StringName = StringName(text.substr(start + 1, end - start - 1))
		var close: String = "[/%s]" % token
		var stop: int = text.find(close, end + 1)
		if stop < 0 or (not description_colors.has(token) and token not in [&"buff", &"damage", &"time"]):
			result += text.substr(cursor, end + 1 - cursor)
			plain += end + 1 - cursor
			cursor = end + 1
			continue
		result += text.substr(cursor, start - cursor)
		plain += start - cursor
		# Giữ số và đơn vị trên cùng dòng, chẳng hạn 2,5 giây.
		var phrase: String = text.substr(end + 1, stop - end - 1).replace(" ", "\u00a0")
		var pen: Color = description_colors.get(token, skin.selected)
		result += "[b][color=#%s]%s[/color][/b]" % [pen.to_html(), phrase]
		spans.append(Vector2i(plain, plain + phrase.length()))
		plain += phrase.length()
		cursor = stop + close.length()
	return result + text.substr(cursor)


## Vòng chọn và dấu dưới tranh dùng chung nét bút hở, không vẽ khung hộp.
func draw_ink_ring(canvas: Control, center: Vector2, radius: float, pen: Color) -> void:
	if radius <= 0.0:
		return
	var weight: float = maxf(charm_focus_width, 0.5)
	canvas.draw_arc(center, radius, -2.84, 2.62, 64, pen, weight, true)
	canvas.draw_arc(center + Vector2.LEFT * weight, radius + weight, 0.40, 4.04, 48,
		Color(pen, pen.a * 0.62), weight * 0.52, true)
	canvas.draw_arc(center + Vector2.DOWN * weight, radius - weight, 3.14, 5.9, 44,
		Color(pen, pen.a * 0.48), weight * 0.48, true)

## Tên nhóm để hở đầu dòng, chỉ kéo nét cọ qua phần giấy trống.
func draw_group_rule(label: Label) -> void:
	var font: Font = label.get_theme_font(&"font")
	var x: float = font.get_string_size(tr(label.text), HORIZONTAL_ALIGNMENT_LEFT, -1, heading_font).x + heading_gap
	var h: float = skin.divider_extent.y
	if x < label.size.x:
		label.draw_texture_rect(skin.divider, Rect2(x, (label.size.y - h) * 0.5, label.size.x - x, h), false, ornament)


## Xén ảnh theo chiều đưa bút thay vì ép ngang cả nét cọ.
func draw_swipe(canvas: Control, center: Vector2, extent: Vector2, amount: float) -> void:
	if amount <= 0.0 or extent.x <= 0.0 or extent.y <= 0.0:
		return
	var part: Vector2 = Vector2(minf(amount, 1.0), 1.0)
	var source: Rect2 = Rect2(Vector2.ZERO, skin.swipe.get_size() * part)
	canvas.draw_texture_rect_region(skin.swipe, Rect2(center - extent * 0.5, extent * part), source, Color(Color.WHITE, amount))


## Dùng cùng nét cọ ở hai danh sách. Chỉ vẽ phần đã lướt qua khi con trỏ đổi hàng.
func draw_folio_focus(canvas: Control, rect: Rect2, left: float, tint: Color, amount: float) -> void:
	if amount <= 0.0:
		return
	var y: float = rect.get_center().y
	var width: float = (rect.size.x - row_inset) * amount
	var height: float = rect.size.y * 0.86
	var source: Rect2 = Rect2(Vector2.ZERO, skin.swipe.get_size() * Vector2(amount, 1.0))
	# Khử màu đỏ gốc của nét son để giữ đúng màu mực từng nguyên tố.
	var wash: Color = Color(tint, 0.115 * amount) / Color(0.55, 0.17, 0.14, 1.0)
	canvas.draw_texture_rect_region(skin.swipe, Rect2(row_inset, y - height * 0.5, width, height), source, wash)
	var pen: Color = Color(folio_pointer, amount)
	var tip: Vector2 = Vector2(row_inset * amount, y)
	var tail: Vector2 = tip - Vector2(row_inset * 0.9, 0)
	canvas.draw_colored_polygon(PackedVector2Array([tail - Vector2.DOWN * row_inset * 0.65, tip,
		tail + Vector2.DOWN * row_inset * 0.65, tail + Vector2.RIGHT * row_inset * 0.32]), pen)
	var length: float = minf(selection_stroke.x * 0.73, rect.size.x - left)
	if length > 0.0:
		canvas.draw_texture_rect_region(skin.swipe, Rect2(left, y + folio_name_font * 0.7, length * amount, mark_height), source, Color(1.45, 1.3, 1.2, amount))


func draw_folio_icon(canvas: Control, texture: Texture2D, center: Vector2, extent: float, amount: float) -> void:
	var bounds: Vector2 = texture.get_size()
	var box: Vector2 = bounds * extent / maxf(maxf(bounds.x, bounds.y), 1.0)
	var strength: float = lerpf(0.84, 1.0, amount)
	canvas.draw_texture_rect(texture, Rect2(center - box * 0.5, box), false, Color(strength, strength, strength))
