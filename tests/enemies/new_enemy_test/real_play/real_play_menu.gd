class_name RealPlayMenu
extends CanvasLayer
## Menu chọn phòng Boss ở level chơi chính + chế độ trang bị (Đúng tiến độ / Đủ đồ tối đa).

signal boss_chosen(preset: RealBossPreset, full_kit: bool)
signal closed

const MENU_THEME := preload("res://ui/theme/menu_theme.tres")

var _full_kit: bool = false
var _prog_btn: Button
var _full_btn: Button
var _kit_note: Label


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 32
	_build_ui()


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if event.is_action_pressed(&"ui_cancel"):
		_close()
		get_viewport().set_input_as_handled()


func _build_ui() -> void:
	var shade := ColorRect.new()
	shade.color = Color(0.015, 0.02, 0.035, 0.80)
	add_child(shade)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var center := CenterContainer.new()
	add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var panel := PanelContainer.new()
	panel.theme = MENU_THEME
	panel.custom_minimum_size = Vector2(780.0, 0.0)
	panel.add_theme_stylebox_override("panel", _panel_style())
	center.add_child(panel)

	var stack := VBoxContainer.new()
	stack.add_theme_constant_override("separation", 12)
	panel.add_child(stack)

	# Header
	var header := HBoxContainer.new()
	stack.add_child(header)
	var title := Label.new()
	title.text = "Dịch chuyển giả lập chơi thật — Phòng Boss Chính"
	title.add_theme_font_size_override("font_size", 21)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title)
	var close_btn := Button.new()
	close_btn.text = "Đóng [Esc]"
	close_btn.focus_mode = Control.FOCUS_NONE
	_style_button(close_btn, Color(0.11, 0.14, 0.20, 0.9), Color(0.45, 0.65, 0.72, 0.6))
	close_btn.pressed.connect(_close)
	header.add_child(close_btn)

	# Mode toggle bar
	var mode_row := HBoxContainer.new()
	mode_row.add_theme_constant_override("separation", 8)
	stack.add_child(mode_row)
	var kit_lbl := Label.new()
	kit_lbl.text = "Trang bị khi vào:"
	kit_lbl.add_theme_font_size_override("font_size", 15)
	mode_row.add_child(kit_lbl)

	var grp := ButtonGroup.new()
	_prog_btn = Button.new()
	_prog_btn.text = "Đúng tiến độ"
	_prog_btn.toggle_mode = true
	_prog_btn.button_group = grp
	_prog_btn.button_pressed = true
	_prog_btn.focus_mode = Control.FOCUS_NONE
	_style_toggle(_prog_btn)
	_prog_btn.pressed.connect(func() -> void: _set_full_kit(false))
	mode_row.add_child(_prog_btn)

	_full_btn = Button.new()
	_full_btn.text = "Đủ đồ tối đa"
	_full_btn.toggle_mode = true
	_full_btn.button_group = grp
	_full_btn.focus_mode = Control.FOCUS_NONE
	_style_toggle(_full_btn)
	_full_btn.pressed.connect(func() -> void: _set_full_kit(true))
	mode_row.add_child(_full_btn)

	_kit_note = Label.new()
	_kit_note.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_kit_note.add_theme_font_size_override("font_size", 13)
	_kit_note.modulate = Color(0.75, 0.88, 0.94, 0.9)
	_kit_note.text = "  (Đúng vũ khí, kỹ năng & bùa như chơi từ đầu đến boss đó)"
	mode_row.add_child(_kit_note)

	# Columns for Map Gió & Map Lửa
	var cols := HBoxContainer.new()
	cols.add_theme_constant_override("separation", 16)
	stack.add_child(cols)

	var wind_col := _make_zone_column("MAP GIÓ (Zone 1)", Color(0.45, 0.92, 0.85))
	var fire_col := _make_zone_column("MAP LỬA (Zone 2)", Color(1.0, 0.56, 0.34))
	cols.add_child(wind_col)
	cols.add_child(fire_col)

	for preset: RealBossPreset in RealBossCatalog.get_presets():
		var target_col: VBoxContainer = wind_col if preset.zone_group == "Map Gió" else fire_col
		target_col.add_child(_make_boss_button(preset))

	var footer := Label.new()
	footer.add_theme_font_size_override("font_size", 13)
	footer.modulate = Color(0.84, 0.90, 0.96, 0.85)
	footer.text = "Trong phòng boss: không ghi đè file save thật · [U] Về phòng test · [I] Chọn quái · [O] Animation/Chiêu"
	stack.add_child(footer)


func _make_zone_column(heading: String, accent: Color) -> VBoxContainer:
	var box := VBoxContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_theme_constant_override("separation", 8)
	var lbl := Label.new()
	lbl.text = heading
	lbl.add_theme_font_size_override("font_size", 16)
	lbl.modulate = accent
	box.add_child(lbl)
	return box


func _make_boss_button(preset: RealBossPreset) -> Button:
	var btn := Button.new()
	btn.focus_mode = Control.FOCUS_NONE
	btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
	btn.custom_minimum_size = Vector2(356.0, 56.0)
	btn.text = "%s\n%s" % [preset.title, preset.subtitle]
	var accent := Color(0.28, 0.78, 0.72, 0.65) if preset.zone_group == "Map Gió" else Color(0.95, 0.50, 0.28, 0.65)
	_style_button(btn, Color(0.085, 0.115, 0.175, 0.94), accent)
	btn.pressed.connect(func() -> void: _pick_preset(preset))
	return btn


func _style_button(btn: Button, fill: Color, border: Color) -> void:
	for state_name: String in ["normal", "hover", "pressed"]:
		var sb := StyleBoxFlat.new()
		sb.bg_color = fill.lightened(0.08) if state_name == "hover" else (fill.lightened(0.14) if state_name == "pressed" else fill)
		sb.border_color = border if state_name == "normal" else border.lightened(0.25)
		sb.set_border_width_all(1)
		sb.set_corner_radius_all(6)
		sb.content_margin_left = 12.0
		sb.content_margin_right = 12.0
		sb.content_margin_top = 6.0
		sb.content_margin_bottom = 6.0
		btn.add_theme_stylebox_override(state_name, sb)


func _style_toggle(btn: Button) -> void:
	_style_button(btn, Color(0.085, 0.115, 0.17, 0.92), Color(0.35, 0.55, 0.65, 0.55))
	var pressed_sb := StyleBoxFlat.new()
	pressed_sb.bg_color = Color(0.14, 0.42, 0.36, 0.98)
	pressed_sb.border_color = Color(0.95, 0.78, 0.32, 0.95)
	pressed_sb.set_border_width_all(2)
	pressed_sb.set_corner_radius_all(6)
	pressed_sb.content_margin_left = 12.0
	pressed_sb.content_margin_right = 12.0
	pressed_sb.content_margin_top = 5.0
	pressed_sb.content_margin_bottom = 5.0
	btn.add_theme_stylebox_override("pressed", pressed_sb)


func _set_full_kit(enabled: bool) -> void:
	_full_kit = enabled
	_kit_note.text = "  (Mở khóa toàn bộ vũ khí, kỹ năng cấp tối đa & bùa)" if enabled else "  (Đúng vũ khí, kỹ năng & bùa như chơi từ đầu đến boss đó)"


func _pick_preset(preset: RealBossPreset) -> void:
	boss_chosen.emit(preset, _full_kit)


func _close() -> void:
	closed.emit()


func _panel_style() -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = Color(0.055, 0.075, 0.115, 0.96)
	box.border_color = Color(0.32, 0.84, 0.78, 0.72)
	box.set_border_width_all(2)
	box.set_corner_radius_all(10)
	box.set_content_margin_all(18)
	return box
