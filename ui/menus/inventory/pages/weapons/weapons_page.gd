class_name WeaponsPage
extends MenuPage
## Trang Vũ khí: mỗi nhóm (WeaponData.Slot: cận chiến, đánh xa...) một hàng tiêu đề + lưới mọi vũ khí đã nhặt của nhóm,
## đánh dấu cái đang trang bị. Enter trên vũ khí khác = trang bị vào nhóm đó (đổi ở đâu cũng được).
## Nhóm dựng từ WeaponData.Slot: thêm nhóm mới = thêm giá trị enum + tên nhóm ở group_titles, không sửa code trang.

## Tên nhóm theo thứ tự giá trị WeaponData.Slot
@export var group_titles: PackedStringArray = PackedStringArray(["Cận chiến", "Đánh xa"])
@export var empty_group_text: String = "Chưa có vũ khí nào."

## Mỗi nhóm: {heading: Label, grid: GridContainer, empty: Label, tiles: Array[WeaponTile]} theo slot
var _groups: Dictionary[int, Dictionary] = {}

@onready var _list: VBoxContainer = $Scroll/Groups


func setup_style(menu_style: InventoryStyle) -> void:
	super(menu_style)
	_list.add_theme_constant_override(&"separation", style.weapon_group_gap)
	for value: int in WeaponData.Slot.values():
		_build_group(value)


func configure_detail(panel: DetailPanel) -> void:
	panel.use_folio_layout()


func get_custom_detail_width() -> float:
	return style.weapon_detail_width


func get_group_tiles(slot: WeaponData.Slot) -> Array[WeaponTile]:
	var tiles: Array[WeaponTile] = []
	if _groups.has(slot):
		tiles.assign(_groups[slot]["tiles"])
	return tiles


func get_group_heading(slot: WeaponData.Slot) -> Label:
	return _groups[slot]["heading"] if _groups.has(slot) else null


func get_group_empty(slot: WeaponData.Slot) -> Label:
	return _groups[slot]["empty"] if _groups.has(slot) else null


func refresh() -> void:
	for slot: int in _groups:
		var group: Dictionary = _groups[slot]
		(group["heading"] as Label).text = tr(_group_title(slot)).to_upper()
		var owned := GameState.get_owned_weapons(slot as WeaponData.Slot)
		var equipped := GameState.get_weapon_in_slot(slot as WeaponData.Slot)
		var bonus: int = player.get_weapon_damage_stat_bonus(slot as WeaponData.Slot) if player else 0
		var tiles: Array = group["tiles"]
		var grid: GridContainer = group["grid"]
		while tiles.size() < owned.size():
			var tile := WeaponTile.new()
			tile.ink_selection = true
			tile.custom_minimum_size = style.weapon_tile_size
			tile.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			tile.zoom_on_focus = false
			bind_tile(tile)
			tile.activated.connect(_on_tile_activated)
			grid.add_child(tile)
			tiles.append(tile)
		while tiles.size() > owned.size():
			var tile: WeaponTile = tiles.pop_back()
			grid.remove_child(tile)
			tile.queue_free()
		for index in owned.size():
			var weapon: WeaponData = owned[index]
			var gets_bonus: bool = weapon.is_ranged() == (slot == WeaponData.Slot.BOW)
			(tiles[index] as WeaponTile).setup(weapon, weapon == equipped, _group_title(slot), bonus if gets_bonus else 0)
		(group["empty"] as Label).visible = owned.is_empty()
	if is_instance_valid(_last_focus) and _last_focus.has_focus():
		detail_changed.emit(_last_focus.get_detail())


func _on_tile_activated(tile: MenuTile) -> void:
	var weapon_tile := tile as WeaponTile
	if weapon_tile.equipped:
		return
	if GameState.equip_owned_weapon(weapon_tile.weapon):
		weapon_tile.flash()
		sound_requested.emit(&"confirm")
	else:
		weapon_tile.shake()
		sound_requested.emit(&"error")
	# Trang bị xong GameState phát progress_changed: màn Tab tự refresh, dấu trang bị đổi theo


func _build_group(slot: int) -> void:
	var heading := Label.new()
	heading.text = tr(_group_title(slot)).to_upper()
	heading.theme_type_variation = UiSkin.HEADING
	heading.add_theme_font_size_override(&"font_size", style.heading_font)
	heading.add_theme_color_override(&"font_color", style.ink)
	heading.draw.connect(style.draw_group_rule.bind(heading))
	var grid := GridContainer.new()
	grid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	grid.add_theme_constant_override(&"v_separation", style.weapon_tile_gap)
	var empty := Label.new()
	empty.text = tr(empty_group_text)
	empty.add_theme_font_size_override(&"font_size", style.body_font)
	empty.add_theme_color_override(&"font_color", style.faint)
	empty.visible = false
	var box := VBoxContainer.new()
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_theme_constant_override(&"separation", roundi(style.heading_gap))
	box.add_child(heading)
	box.add_child(grid)
	box.add_child(empty)
	_list.add_child(box)
	_groups[slot] = {"heading": heading, "grid": grid, "empty": empty, "tiles": []}


func _group_title(slot: int) -> String:
	return group_titles[slot] if slot < group_titles.size() else str(slot)
