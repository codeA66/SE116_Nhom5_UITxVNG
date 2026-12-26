class_name DetailPanel
extends VBoxContainer
## Bảng chi tiết bên phải màn Tab: hình lớn, tên chữ có chân, dòng phụ, nét hoa văn, các đoạn mô tả, câu truyện, hướng dẫn.
## Phần mô tả nằm trong vùng cuộn: nội dung dài không đẩy giãn cả màn.
## Hình kỹ năng dùng lại hình cáo nét trắng của bảng nhận kỹ năng (AbilityIllustration). Chỉ vẽ lại khi đổi ô đang chọn.

## Giới hạn tranh để phần chữ và chỉ số vẫn vừa trên khung 720p.
const WEAPON_HEIGHT_LIMIT: float = 240.0
const ELEMENT_HEIGHT_LIMIT: float = 290.0
const ACQUIRE_DATA: Resource = preload("res://resources/feedback/ability_acquire/ability_acquire_default.tres")

var _style: InventoryStyle
var _ornamented: bool = false
var _ink_layout: bool = false
var _art_tween: Tween
var _height_tween: Tween
var _art_control: Control
var _ink_title: String = ""
var _monogram: String = ""
var _reveal: float = 1.0
## Nhãn đoạn mô tả dựng sẵn, dùng lại khi đổi ô (không tạo node mới mỗi lần chọn)
var _section_labels: Array[Label] = []
var _highlight_labels: Array[RichTextLabel] = []
var _marks: Dictionary[RichTextLabel, Array] = {}
var _description_font: Font
var _description_bold: FontVariation
## Khối riêng của ô đang hiện (xóa khi đổi ô)
var _spawned_blocks: Array[Control] = []
## Nhãn bảng chỉ số dựng sẵn (cặp tên / giá trị), dùng lại khi đổi ô
var _stat_labels: Array[Label] = []
var _featured_cells: Array[PanelContainer] = []
var _featured_plain_style: StyleBoxEmpty
var _default_icon_size: Vector2
## Chấm cấp đang vẽ: (cấp, cấp tối đa); y <= 0 = ẩn
var _pip_values: Vector2i = Vector2i.ZERO
var _pip_color: Color = Color.WHITE


@onready var _art_box: Control = $ArtBox
@onready var _illustration: AbilityIllustration = $ArtBox/Illustration
@onready var _figure_stage: SubViewport = $ArtBox/Illustration/Stage
@onready var _art_icon: TextureRect = $ArtBox/Icon
@onready var _title: Label = $Title
@onready var _subtitle: Label = $Subtitle
@onready var _pips: Control = $Pips
@onready var _rule: ColorRect = $Rule
@onready var _charm_rule: Control = $CharmRule
@onready var _scroll: ScrollContainer = $Scroll
@onready var _sections: VBoxContainer = $Scroll/Content/Sections

@onready var _stats: GridContainer = $Scroll/Content/Stats
@onready var _lore: Label = $Scroll/Content/Lore
@onready var _hint_row: HBoxContainer = $HintRow
@onready var _hint: Label = $HintRow/Hint
@onready var _hint_key: KeyGlyph = $HintRow/HintKey
@onready var _painting: TextureRect = $Painting
@onready var _stat_rule: Control = $Scroll/Content/StatRule
@onready var _featured_stats: GridContainer = $Scroll/Content/FeaturedStats


func _enter_tree() -> void:
	# Tách tham số nét mực trước khi Illustration gán vật liệu lên model.
	# Màn nhận kỹ năng dùng cùng scene, cần giữ màu và độ sáng riêng.
	var preview: AbilityIllustration = $ArtBox/Illustration
	preview.body_material = preview.body_material.duplicate(true) as ShaderMaterial
	var figure: TextureRect = $ArtBox/Illustration/Figure
	figure.material = figure.material.duplicate() as ShaderMaterial
	var art: TextureRect = $ArtBox/Illustration/Art
	art.material = art.material.duplicate() as ShaderMaterial


func configure(style: InventoryStyle) -> void:
	_style = style
	_description_font = get_theme_font(&"font", &"Label")
	_description_bold = FontVariation.new()
	_description_bold.base_font = _description_font
	# Biến thể lồng nhau không tự nhận độ đậm của phông gốc, phải chép sang
	if _description_font is FontVariation:
		_description_bold.variation_opentype = (_description_font as FontVariation).variation_opentype
	_description_bold.variation_embolden = style.description_embolden
	_default_icon_size = _art_icon.custom_minimum_size
	custom_minimum_size.x = style.detail_width
	_art_box.custom_minimum_size.y = style.detail_art_height
	# Tùy chỉnh trên bản sao, giữ nguyên dữ liệu nhận kỹ năng.
	var data: Resource = ACQUIRE_DATA.duplicate()
	data.set(&"illustration_size", style.detail_art_height)
	data.set(&"figure_fill_color", style.skin.night)
	data.set(&"figure_line_color", style.skin.light)
	data.set(&"figure_rim_strength", style.figure_rim)
	data.set(&"figure_glow_strength", style.figure_glow)
	data.set(&"figure_halo_strength", 0.0)
	_illustration.configure(data)
	_title.theme_type_variation = UiSkin.HEADING
	_title.add_theme_font_size_override(&"font_size", style.detail_title_font)
	_title.add_theme_color_override(&"font_color", style.ink)
	_subtitle.add_theme_font_size_override(&"font_size", style.heading_font)
	_subtitle.add_theme_color_override(&"font_color", style.dim)
	_featured_plain_style = StyleBoxEmpty.new()
	_rule.color = Color(style.ornament, 0.43)
	_lore.add_theme_font_size_override(&"font_size", style.lore_font)
	_lore.add_theme_color_override(&"font_color", style.faint)
	_hint.add_theme_font_size_override(&"font_size", style.lore_font)
	_hint.add_theme_color_override(&"font_color", style.dim)
	_hint_key.font_size = style.key_font
	_hint_key.text_color = style.ink
	_hint_key.border_color = Color(style.dim, 0.7)
	_hint_key.fill_color = Color(0.0, 0.0, 0.0, 0.45)
	_pips.custom_minimum_size.y = style.level_gem_size * 3.2
	_pips.draw.connect(_draw_pips)
	_art_box.draw.connect(_draw_medallion)
	_stat_rule.draw.connect(_draw_rule.bind(_stat_rule))
	_charm_rule.draw.connect(_draw_rule.bind(_charm_rule))
	_hint_row.draw.connect(_draw_action)
	_style_scrollbar()
	show_entry(null)


## Cấp đang hiển thị ở hàng ngọc của mục được chọn.
func get_pips() -> Vector2i:
	return _pip_values


func set_page_appearance(palette: InventoryStyle, ornamented: bool) -> void:
	_end_reveal()
	_ink_layout = false
	_ink_title = ""
	_monogram = ""
	_style = palette
	_ornamented = ornamented
	_art_box.queue_redraw()
	_hint_row.queue_redraw()
	_hint_row.custom_minimum_size.y = palette.action_size.y if ornamented else 0.0
	_hint.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_hint.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_hint.add_theme_font_size_override(&"font_size", palette.body_font if ornamented else palette.lore_font)
	_title.add_theme_font_size_override(&"font_size", palette.title_font if ornamented else palette.detail_title_font)
	_title.add_theme_color_override(&"font_color", palette.ink)
	_subtitle.add_theme_color_override(&"font_color", palette.dim)
	_lore.add_theme_color_override(&"font_color", palette.faint)
	_hint_key.text_color = palette.ink
	_hint_key.border_color = Color(palette.dim, 0.7)
	for label: RichTextLabel in _highlight_labels:
		label.add_theme_color_override(&"default_color", palette.dim if ornamented else palette.ink)


## Trang đăng ký bố cục dùng nét mực, không áp lên trang trợ giúp.
func use_ink_layout() -> void:
	_ink_layout = true
	_title.add_theme_font_size_override(&"font_size", _style.title_font)
	_hint_row.custom_minimum_size.y = _style.action_size.y
	_hint.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_hint.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING
	_hint.add_theme_font_size_override(&"font_size", _style.body_font)
	_hint.add_theme_color_override(&"font_color", _style.ink)


func use_folio_layout() -> void:
	use_ink_layout()
	_title.max_lines_visible = 1
	_title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_title.mouse_filter = Control.MOUSE_FILTER_PASS


## Giới hạn riêng trang có nhiều chữ để vùng mô tả luôn còn chỗ cuộn.
func set_art_layout(art_size: Vector2, title_lines: int) -> void:
	var compact: bool = art_size != Vector2.ZERO
	_art_box.custom_minimum_size.y = art_size.x if compact else _style.detail_art_height
	_art_icon.custom_minimum_size = Vector2.ONE * art_size.y if compact else _default_icon_size
	_title.max_lines_visible = title_lines
	_title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS if compact else TextServer.OVERRUN_NO_TRIMMING
	_title.mouse_filter = Control.MOUSE_FILTER_PASS if compact else Control.MOUSE_FILTER_IGNORE
	_hint.add_theme_color_override(&"font_color", _style.charm_preview_color if compact else _style.dim)


func show_entry(entry: DetailEntry) -> void:
	var empty := entry == null
	_title.text = "" if empty else entry.title
	_title.tooltip_text = _title.text if _title.max_lines_visible > 0 else ""
	_subtitle.text = "" if empty else entry.subtitle
	_subtitle.visible = not _subtitle.text.is_empty()
	_rule.visible = not empty and not (_ornamented or _ink_layout)
	_charm_rule.visible = not empty and (_ornamented or _ink_layout)
	var has_feature: bool = not empty and entry.column_stats and not entry.stats.is_empty()
	var same_art: bool = not empty and _painting.visible and _painting.texture == entry.painting
	_painting.texture = entry.painting if entry else null
	_painting.visible = _painting.texture != null
	if _painting.visible:
		var target: float = _style.folio_height.x if has_feature else _style.folio_height.y
		var limit: float = WEAPON_HEIGHT_LIMIT if has_feature else ELEMENT_HEIGHT_LIMIT
		var inset: float = _style.action_size.y if has_feature and not entry.hint.is_empty() else 0.0
		var height: float = maxf(_default_icon_size.y, minf(target, limit) - inset)
		if same_art and height > _painting.custom_minimum_size.y and _style.art_time > 0.0:
			# Khi trang bị xong, tranh mở xuống phần trống vừa nhường lại bởi nút xác nhận.
			if not _height_tween or not _height_tween.is_running():
				_height_tween = create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
				_height_tween.tween_property(_painting, "custom_minimum_size:y", height, _style.art_time)
		else:
			if _height_tween:
				_height_tween.kill()
				_height_tween = null
			_painting.custom_minimum_size.y = height
		_subtitle.add_theme_color_override(&"font_color", _style.dim if has_feature else entry.accent.lerp(_style.ink, 0.32))
	_show_art(null if _painting.visible else entry)
	if has_feature:
		_charm_rule.hide()
	_show_featured(entry if has_feature else null)
	_show_sections(entry)
	_show_pips(entry)
	_show_stats(null if has_feature else entry)
	_lore.text = "" if empty else entry.lore
	_lore.visible = not _lore.text.is_empty()
	_hint.text = "" if empty else entry.hint
	_hint_key.text = "" if empty else entry.hint_key
	_hint_key.visible = not _hint_key.text.is_empty() and not _hint.text.is_empty()
	# Có ô phím: chữ đi liền sau ô phím; không có thì chữ nằm giữa
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT if _hint_key.visible else HORIZONTAL_ALIGNMENT_CENTER
	_hint.tooltip_text = _hint.text
	# Ô mới: cuộn về đầu phần mô tả
	_scroll.scroll_vertical = 0
	_hint_row.visible = not _hint.text.is_empty()
	if _ink_layout:
		_present_art(entry)


func _present_art(entry: DetailEntry) -> void:
	var title: String = entry.title if entry else ""
	_monogram = tr(title).left(1) if entry and not entry.art_texture and not entry.art_ability else ""
	if not _monogram.is_empty():
		_art_box.show()
	_art_box.queue_redraw()
	_hint_row.queue_redraw()
	if _ink_title == title:
		return
	_end_reveal()
	_ink_title = title
	if title.is_empty() or _style.art_time <= 0.0:
		return
	_art_control = _painting if _painting.visible else _art_box
	_apply_reveal(0.0)
	_art_tween = create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_art_tween.tween_method(_apply_reveal, 0.0, 1.0, _style.art_time)


func _apply_reveal(amount: float) -> void:
	_reveal = amount
	if _art_control:
		_art_control.pivot_offset = _art_control.size * 0.5
		_art_control.scale = Vector2.ONE * lerpf(1.0 - _style.art_lift, 1.0, amount)
		_art_control.rotation = _style.art_tilt * (amount - 1.0)
		_art_control.modulate.a = amount
		if _illustration.visible:
			_illustration.set_reveal(amount)
	_charm_rule.queue_redraw()
	_stat_rule.queue_redraw()
	_hint_row.queue_redraw()


func _end_reveal() -> void:
	if _height_tween:
		_height_tween.kill()
		_height_tween = null
	if _art_tween:
		_art_tween.kill()
		_art_tween = null
		_apply_reveal(1.0)
	_art_control = null


func _draw_medallion() -> void:
	if _ink_layout and not _illustration.visible:
		var center: Vector2 = _art_box.size * 0.5
		_style.draw_ink_ring(_art_box, center, _art_box.size.y * _style.ring_ratio, _style.ornament)
		if not _monogram.is_empty():
			var font: Font = _art_box.get_theme_default_font()
			var font_size: int = _style.title_font * 2
			var y: float = center.y + (font.get_ascent(font_size) - font.get_descent(font_size)) * 0.5
			_art_box.draw_string(font, Vector2(0, y), _monogram, HORIZONTAL_ALIGNMENT_CENTER, _art_box.size.x, font_size, _style.ink)
	elif _ornamented and _art_icon.visible:
		_style.draw_ink_ring(_art_box, _art_box.size * 0.5, _art_box.size.y * 0.46, _style.ornament)


func _draw_rule(rule: Control) -> void:
	if _style:
		var texture: Texture2D = _style.skin.divider
		var part: Vector2 = Vector2(_reveal, 1.0)
		var inset: float = rule.size.x * 0.08 if rule == _stat_rule or _painting.visible else 0.0
		var dest: Rect2 = Rect2(Vector2(inset, 0), (rule.size - Vector2(2.0 * inset, 0)) * part)
		rule.draw_texture_rect_region(texture, dest, Rect2(Vector2.ZERO, texture.get_size() * part), _style.ornament)


func _draw_action() -> void:
	if _ink_layout:
		_style.draw_swipe(_hint_row, _hint_row.size * 0.5, _style.action_size.min(_hint_row.size), _reveal)
	elif _ornamented:
		var extent: Vector2 = _style.action_size.min(_hint_row.size)
		_hint_row.draw_texture_rect(_style.skin.swipe, Rect2((_hint_row.size - extent) * 0.5, extent), false)


## Tắt vẽ hình cáo (đóng màn Tab)
func release() -> void:
	_end_reveal()
	_illustration.release()


func _show_featured(entry: DetailEntry) -> void:
	_featured_stats.visible = entry != null
	_stat_rule.visible = entry != null
	if entry == null:
		return
	var count: int = entry.stats.size()
	_featured_stats.columns = mini(count, 5)
	while _featured_cells.size() < count:
		var cell: PanelContainer = PanelContainer.new()
		cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cell.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cell.add_theme_stylebox_override(&"panel", _featured_plain_style)
		var column: VBoxContainer = VBoxContainer.new()
		column.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cell.add_child(column)
		var caption: Label = Label.new()
		caption.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		caption.add_theme_color_override(&"font_color", _style.dim)
		column.add_child(caption)
		var value: Label = Label.new()
		value.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		value.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		value.add_theme_color_override(&"font_color", _style.ink)
		column.add_child(value)
		_featured_stats.add_child(cell)
		_featured_cells.append(cell)
	for index: int in _featured_cells.size():
		var cell: PanelContainer = _featured_cells[index]
		cell.visible = index < count
		if cell.visible:
			var column: VBoxContainer = cell.get_child(0) as VBoxContainer
			var caption: Label = column.get_child(0) as Label
			var value: Label = column.get_child(1) as Label
			caption.text = tr(str(entry.stats[index]["label"]))
			value.text = tr(str(entry.stats[index]["value"]))
			caption.tooltip_text = caption.text
			value.tooltip_text = value.text
			caption.add_theme_font_size_override(&"font_size", _style.key_font if count > 3 else _style.heading_font)
			value.add_theme_font_size_override(&"font_size", _style.body_font if count > 3 else _style.folio_name_font)
			# Cột dài có thể mượn khoảng trống của cột ngắn khi đổi ngôn ngữ.
			var font: Font = caption.get_theme_font(&"font")
			var width: float = font.get_string_size(caption.text, HORIZONTAL_ALIGNMENT_LEFT, -1, caption.get_theme_font_size(&"font_size")).x
			caption.custom_minimum_size.x = minf(ceilf(width), _style.weapon_detail_width / maxi(count - 1, 1))


func _show_art(entry: DetailEntry) -> void:
	var ability := entry.art_ability if entry else null
	var use_figure := ability != null and not ability.illustration_animation.is_empty()
	_illustration.visible = use_figure
	if use_figure:
		_illustration.setup(ability)
		# Khung đầu có thể còn dáng cũ do xương chưa cập nhật sau khi đổi kỹ năng.
		if not RenderingServer.frame_post_draw.is_connected(_finish_pose):
			RenderingServer.frame_post_draw.connect(_finish_pose, CONNECT_ONE_SHOT)
		_illustration.set_reveal(1.0)
	else:
		_illustration.release()
	var texture := entry.art_texture if entry else null
	_art_icon.visible = not use_figure and texture != null
	_art_icon.texture = texture
	# Chưa có hình vẽ (vật phẩm, bùa mới): bỏ khung hình để chữ không bị đẩy xuống quá xa
	_art_box.visible = use_figure or texture != null
	if entry:
		_art_icon.modulate = entry.accent


func _finish_pose() -> void:
	# Chốt dáng ở khung kế rồi chỉ chạy phần mực 2D.
	if _figure_stage.render_target_update_mode == SubViewport.UPDATE_ALWAYS:
		_figure_stage.render_target_update_mode = SubViewport.UPDATE_ONCE


## Đoạn chữ dùng lại nhãn dựng sẵn; khối riêng (lộ trình nâng cấp...) được chèn đúng thứ tự giữa các đoạn.
## Khối của ô cũ bị xóa khi đổi ô (chỉ chạy khi đổi ô, không chạy mỗi frame)
func _show_sections(entry: DetailEntry) -> void:
	for old: Control in _spawned_blocks:
		if is_instance_valid(old):
			old.queue_free()
	_spawned_blocks.clear()
	var sections: Array[Dictionary] = []
	if entry:
		sections = entry.sections
	var text_count: int = 0
	var highlighted_count: int = 0
	for section: Dictionary in sections:
		if section.has("block"):
			continue
		if bool(section.get("highlighted", false)):
			highlighted_count += 1
		else:
			text_count += 1
	_ensure_section_labels(text_count)
	_ensure_highlight_labels(highlighted_count)
	var label_index: int = 0
	var highlighted_index: int = 0
	for order in sections.size():
		var section: Dictionary = sections[order]
		if section.has("block"):
			var block: Control = section["block"]
			_sections.add_child(block)
			_sections.move_child(block, order)
			_spawned_blocks.append(block)
			continue
		if bool(section.get("highlighted", false)):
			var rich_label: RichTextLabel = _highlight_labels[highlighted_index]
			highlighted_index += 1
			rich_label.show()
			_sections.move_child(rich_label, order)
			var rich_heading: String = tr(String(section["heading"])).to_upper()
			var rich_body: String = _style.highlight_description(tr(String(section["text"])), _marks[rich_label])
			if _ornamented:
				rich_label.text = "[center]" + rich_body + "[/center]"
			else:
				rich_label.text = rich_body if rich_heading.is_empty() else rich_heading + "\n" + rich_body
			continue
		var label := _section_labels[label_index]
		label_index += 1
		label.visible = true
		_sections.move_child(label, order)
		var heading := String(section["heading"])
		var body: String = tr(String(section["text"]))
		label.text = body if heading.is_empty() else "%s\n%s" % [tr(heading).to_upper(), body]
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER if _ornamented or _ink_layout else HORIZONTAL_ALIGNMENT_LEFT
		label.add_theme_color_override(&"font_color", _style.warning if section["warning"] else _style.ink)
	for index in range(label_index, _section_labels.size()):
		_section_labels[index].visible = false
	for index: int in range(highlighted_index, _highlight_labels.size()):
		_highlight_labels[index].hide()
		_highlight_labels[index].text = ""


func _show_pips(entry: DetailEntry) -> void:
	_pip_values = Vector2i(entry.level, entry.max_level) if entry else Vector2i.ZERO
	_pip_color = entry.accent if entry else Color.WHITE
	# Tranh ngang đã có hàng ngọc bên trái, tránh lặp cùng thông tin.
	_pips.visible = _pip_values.y > 0 and not _painting.visible
	_pips.queue_redraw()


## Hàng chấm cấp: đã có = màu nguyên tố, cấp đang dùng có quầng sáng, chưa có = viên tối (không ghi tên cấp sau)
func _draw_pips() -> void:
	var count := _pip_values.y
	if count <= 0:
		return
	var gap := _style.level_gem_size * 2.6
	var start := Vector2(_pips.size.x * 0.5 - gap * float(count - 1) * 0.5, _pips.size.y * 0.5)
	for index in count:
		var state := LevelGem.GemState.CURRENT if index == _pip_values.x - 1 			else (LevelGem.GemState.OWNED if index < _pip_values.x else LevelGem.GemState.LOCKED)
		LevelGem.draw_gem(_pips, start + Vector2(gap * index, 0.0), _style.level_gem_size, state, _pip_color, _style.faint)


## Bảng chỉ số: nhãn dựng sẵn dùng lại, chỉ chạy khi đổi ô
func _show_stats(entry: DetailEntry) -> void:
	var stats: Array[Dictionary] = []
	if entry:
		stats = entry.stats
	while _stat_labels.size() < stats.size() * 2:
		var label := Label.new()
		label.add_theme_font_size_override(&"font_size", _style.body_font)
		var is_value := _stat_labels.size() % 2 == 1
		label.add_theme_color_override(&"font_color", _style.ink if is_value else _style.dim)
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT if is_value else HORIZONTAL_ALIGNMENT_LEFT
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_stats.add_child(label)
		_stat_labels.append(label)
	for index in _stat_labels.size():
		var row: int = floori(index / 2.0)
		var used := row < stats.size()
		_stat_labels[index].visible = used
		if used:
			var key := "value" if index % 2 == 1 else "label"
			var text := tr(String(stats[row].get(key, "")))
			_stat_labels[index].text = text if index % 2 == 1 else text.to_upper()
	_stats.visible = not stats.is_empty()


## Thanh cuộn dọc mảnh (vạch mờ, con trượt màu chữ phụ) thay cho thanh dày mặc định của theme
func _style_scrollbar() -> void:
	var bar := _scroll.get_v_scroll_bar()
	var track := StyleBoxFlat.new()
	track.bg_color = Color(_style.faint, 0.25)
	track.content_margin_left = _style.detail_scrollbar_width * 0.5
	track.content_margin_right = _style.detail_scrollbar_width * 0.5
	var grabber := StyleBoxFlat.new()
	grabber.bg_color = _style.dim
	grabber.set_corner_radius_all(int(_style.detail_scrollbar_width))
	var grabber_hot := grabber.duplicate() as StyleBoxFlat
	grabber_hot.bg_color = _style.ink
	bar.add_theme_stylebox_override(&"scroll", track)
	bar.add_theme_stylebox_override(&"scroll_focus", track)
	bar.add_theme_stylebox_override(&"grabber", grabber)
	bar.add_theme_stylebox_override(&"grabber_highlight", grabber_hot)
	bar.add_theme_stylebox_override(&"grabber_pressed", grabber_hot)
	bar.custom_minimum_size.x = _style.detail_scrollbar_width


func _ensure_section_labels(count: int) -> void:
	while _section_labels.size() < count:
		var label := Label.new()
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.add_theme_font_size_override(&"font_size", _style.body_font)
		_sections.add_child(label)
		_section_labels.append(label)


func _ensure_highlight_labels(count: int) -> void:
	# Dùng lại nhãn để đổi bùa liên tục không tạo lại font hay cây giao diện.
	while _highlight_labels.size() < count:
		var label: RichTextLabel = RichTextLabel.new()
		label.bbcode_enabled = true
		label.add_theme_constant_override(&"line_separation", _style.charm_section_gap)
		label.fit_content = true
		label.scroll_active = false
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		label.focus_mode = Control.FOCUS_NONE
		label.add_theme_font_override(&"normal_font", _description_font)
		label.add_theme_font_override(&"bold_font", _description_bold)
		label.add_theme_font_size_override(&"normal_font_size", _style.body_font)
		label.add_theme_font_size_override(&"bold_font_size", _style.body_font)
		label.add_theme_color_override(&"default_color", _style.dim if _ornamented else _style.ink)
		_sections.add_child(label)
		var spans: Array[Vector2i] = []
		_marks[label] = spans
		label.draw.connect(_draw_marks.bind(label))
		_highlight_labels.append(label)


## Dựa vào dòng thật của RichTextLabel để nét son không gạch nhầm chữ khi xuống dòng.
func _draw_marks(label: RichTextLabel) -> void:
	if not _ornamented or _marks[label].is_empty():
		return
	var plain: String = label.get_parsed_text()
	var height: float = _style.mark_height
	var bleed: float = _style.mark_bleed
	for line: int in label.get_line_count():
		var bounds: Vector2i = label.get_line_range(line)
		var x: float = (label.size.x - label.get_line_width(line)) * 0.5
		# Chiều cao dòng bao gồm khoảng cách tới dòng sau, nét cọ bám vào chân chữ.
		var y: float = label.get_line_offset(line) + label.get_line_height(line) - height * 0.5 - _style.charm_section_gap * 0.75
		var cursor: int = bounds.x
		for span: Vector2i in _marks[label]:
			var start: int = maxi(span.x, bounds.x)
			var end: int = mini(span.y, bounds.y)
			if start >= end:
				continue
			x += _text_width(_description_font, plain.substr(cursor, start - cursor))
			var width: float = _text_width(_description_bold, plain.substr(start, end - start))
			var dest: Rect2 = Rect2(x - bleed, y, width + bleed * 2.0, height)
			label.draw_texture_rect(_style.skin.swipe, dest, false)
			x += width
			cursor = end


func _text_width(font: Font, content: String) -> float:
	return font.get_string_size(content, HORIZONTAL_ALIGNMENT_LEFT, -1, _style.body_font).x
