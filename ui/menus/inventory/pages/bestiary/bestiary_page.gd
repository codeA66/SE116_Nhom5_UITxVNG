class_name BestiaryPage
extends MenuPage
## Trang Quái (Sổ Quái Vật): mỗi khu một nhóm ô theo thứ tự danh mục GameState.BESTIARY.
## Khu chỉ hiện khi đã hạ ít nhất một loài trong khu (không lộ trước khu chưa tới); trong khu, loài chưa hạ là ô khóa.
## Thêm loài / khu = thêm .tres vào danh mục, không sửa trang này.

## Số ô mỗi hàng
@export_range(1, 12) var columns: int = 4
## Bảng chi tiết rộng hơn mặc định cho đoạn truyện; lưới 4 cột vẫn vừa phần còn lại của màn Tab 1280px
@export var detail_width: float = 520.0
## Khoảng cách ngang / dọc giữa các ô (px)
@export var tile_gap: Vector2i = Vector2i(12, 14)
## Khoảng cách giữa các khu (px)
@export var region_gap: int = 26

var _tiles: Array[BestiaryTile] = []
## Khối dựng sẵn cho từng khu (tiêu đề + lưới), dùng lại khi refresh
var _blocks: Array[VBoxContainer] = []
var _preview_active: bool = false

@onready var _scroll: ScrollContainer = $Layout/Scroll
@onready var _list: VBoxContainer = $Layout/Scroll/List
@onready var _empty: Label = $Layout/Empty
@onready var _heading: Label = $Layout/Heading
@onready var _total: Label = $Layout/Total


func setup_style(menu_style: InventoryStyle) -> void:
	super(menu_style)
	_heading.theme_type_variation = UiSkin.HEADING
	_heading.add_theme_font_size_override(&"font_size", style.heading_font)
	_heading.add_theme_color_override(&"font_color", style.dim)
	_total.add_theme_font_size_override(&"font_size", style.key_font)
	_total.add_theme_color_override(&"font_color", style.faint)
	_empty.add_theme_font_size_override(&"font_size", style.body_font)
	_empty.add_theme_color_override(&"font_color", style.faint)
	_list.add_theme_constant_override(&"separation", region_gap)


func get_custom_detail_width() -> float:
	return detail_width


func configure_detail(panel: DetailPanel) -> void:
	panel.use_ink_layout()
	panel.set_art_layout(style.item_art_size, 2)


func refresh() -> void:
	_preview_active = OS.is_debug_build() and Dev.is_bestiary_preview_active()
	var regions: Array[BestiaryRegion] = []
	var recorded := 0
	var total := 0
	for region: BestiaryRegion in GameState.BESTIARY.regions:
		if region == null:
			continue
		var found := _count_visible_entries(region)
		recorded += found
		total += region.entries.size()
		if found > 0:
			regions.append(region)
	_tiles.clear()
	for index in regions.size():
		_fill_block(_block_at(index), regions[index])
	for index in range(regions.size(), _blocks.size()):
		_blocks[index].visible = false
	_total.text = tr("Đã ghi chép %d / %d") % [recorded, total]
	_empty.visible = regions.is_empty()
	_scroll.visible = not regions.is_empty()
	if is_instance_valid(_last_focus) and _last_focus.has_focus():
		detail_changed.emit(_last_focus.get_detail())


func _count_visible_entries(region: BestiaryRegion) -> int:
	var found := 0
	for entry: BestiaryEntryData in region.entries:
		if entry and (_preview_active or GameState.get_kill_count(entry.id) > 0):
			found += 1
	return found


func _fill_block(block: VBoxContainer, region: BestiaryRegion) -> void:
	block.visible = true
	var title := block.get_child(0).get_child(0) as Label
	var count := block.get_child(0).get_child(1) as Label
	var grid := block.get_child(1) as GridContainer
	title.text = "%s  ·  %s" % [tr(region.display_name), tr(region.subtitle)] if not region.subtitle.is_empty() else tr(region.display_name)
	title.queue_redraw()
	count.text = "%d / %d" % [_count_visible_entries(region), region.entries.size()]
	grid.columns = columns
	var entries: Array[BestiaryEntryData] = []
	for entry: BestiaryEntryData in region.entries:
		if entry:
			entries.append(entry)
	while grid.get_child_count() < entries.size():
		var tile := BestiaryTile.new()
		tile.ink_selection = true
		tile.custom_minimum_size = style.item_tile_size
		bind_tile(tile)
		tile.focused.connect(_on_bestiary_tile_focused)
		grid.add_child(tile)
	while grid.get_child_count() > entries.size():
		var extra := grid.get_child(grid.get_child_count() - 1)
		grid.remove_child(extra)
		extra.queue_free()
	for index in entries.size():
		var tile := grid.get_child(index) as BestiaryTile
		var entry := entries[index]
		tile.setup(entry, region, GameState.get_kill_count(entry.id), not GameState.is_bestiary_seen(entry.id), _preview_active)
		_tiles.append(tile)


func _block_at(index: int) -> VBoxContainer:
	while _blocks.size() <= index:
		var block := VBoxContainer.new()
		block.mouse_filter = Control.MOUSE_FILTER_IGNORE
		block.add_theme_constant_override(&"separation", int(style.heading_gap))
		var header := HBoxContainer.new()
		header.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var title := Label.new()
		# Chữ ghép từ các phần đã dịch: tắt tự dịch để không tra lại cả câu
		title.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		title.clip_text = true
		title.mouse_filter = Control.MOUSE_FILTER_IGNORE
		title.theme_type_variation = UiSkin.HEADING
		title.add_theme_font_size_override(&"font_size", style.heading_font)
		title.add_theme_color_override(&"font_color", style.ink)
		title.draw.connect(style.draw_group_rule.bind(title))
		var count := Label.new()
		count.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		count.mouse_filter = Control.MOUSE_FILTER_IGNORE
		count.add_theme_font_size_override(&"font_size", style.heading_font)
		count.add_theme_color_override(&"font_color", style.dim)
		header.add_child(title)
		header.add_child(count)
		var grid := GridContainer.new()
		grid.mouse_filter = Control.MOUSE_FILTER_IGNORE
		grid.add_theme_constant_override(&"h_separation", tile_gap.x)
		grid.add_theme_constant_override(&"v_separation", tile_gap.y)
		block.add_child(header)
		block.add_child(grid)
		_list.add_child(block)
		_blocks.append(block)
	return _blocks[index]


func _on_bestiary_tile_focused(tile: MenuTile) -> void:
	var bestiary_tile := tile as BestiaryTile
	if bestiary_tile and bestiary_tile.kills > 0 and not _preview_active:
		bestiary_tile.mark_seen()
		GameState.mark_bestiary_seen(bestiary_tile.entry.id)
