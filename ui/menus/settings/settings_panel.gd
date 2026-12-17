class_name SettingsPanel
extends VBoxContainer
## Khung Cài đặt dùng chung: hàng mục (Âm thanh / Hiển thị / Điều khiển / Ngôn ngữ) và các dòng của mục đang chọn.
## Mọi giá trị đọc ghi qua autoload Settings, nên menu chính và menu tạm dừng luôn hiện giống nhau.
## Thêm mục mới = thêm một hàm dựng dòng vào CATEGORIES; thêm loại dòng mới = kế thừa SettingRow.

## Dòng được chọn đổi: nơi chứa hiện mô tả
signal row_focused(title: String, description: String)
## Xin nơi chứa phát âm thanh (move / confirm)
signal sound_requested(kind: StringName)

const CATEGORIES: Array[Dictionary] = [
	{"title": "Âm thanh", "build": &"_build_audio"},
	{"title": "Hiển thị", "build": &"_build_display"},
	{"title": "Điều khiển", "build": &"_build_controls"},
	{"title": "Tay cầm", "build": &"_build_gamepad"},
	{"title": "Ngôn ngữ", "build": &"_build_language"},
]

@export_group("Trình bày")
@export var panel_style: SettingsPanelStyle
@export var show_description: bool = true

var _tabs: Array[InkButton] = []
var _pages: Array[VBoxContainer] = []
var _sheets: Array[ScrollContainer] = []
var _current: int = 0
var _listening: KeybindRow
var _last_row: SettingRow
var _turn: Tween
var _stroke: Tween

@onready var _choices: HBoxContainer = $Tabs/Choices
@onready var _brush: TextureRect = $Tabs/Brush
@onready var _holder: Control = $Pages
@onready var _description: Label = $Description


func _ready() -> void:
	if panel_style == null:
		panel_style = SettingsPanelStyle.new()
	theme = panel_style.skin.panel_theme(false)
	_choices.add_theme_constant_override(&"separation", panel_style.tab_gap)
	_brush.texture = panel_style.skin.underline
	_brush.modulate = panel_style.accent
	_brush.size = panel_style.marker_size
	for index: int in CATEGORIES.size():
		_add_category(index)
	for index: int in _tabs.size():
		var tab: InkButton = _tabs[index]
		tab.focus_neighbor_left = tab.get_path_to(_tabs[maxi(0, index - 1)])
		tab.focus_neighbor_right = tab.get_path_to(_tabs[mini(_tabs.size() - 1, index + 1)])
	_description.add_theme_font_size_override(&"font_size", panel_style.description_font)
	_description.add_theme_color_override(&"font_color", panel_style.dim)
	_description.visible = show_description
	_choices.sort_children.connect(_place_brush)
	_holder.resized.connect(_fit_sheets)
	_fit_sheets()
	visibility_changed.connect(_reset_motion)
	_show_category(0)
	Settings.changed.connect(_refresh_rows.unbind(1))
	Settings.bindings_changed.connect(_refresh_rows)
	GamepadControls.mode_changed.connect(_refresh_rows.unbind(1))


func _input(event: InputEvent) -> void:
	if not is_visible_in_tree():
		return
	if _listening:
		if _listening.capture(event):
			get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed(&"menu_prev_page"):
		_step_category(-1)
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed(&"menu_next_page"):
		_step_category(1)
		get_viewport().set_input_as_handled()


func focus_default() -> void:
	get_active_tab().grab_focus()


func select_category(index: int) -> void:
	if index >= 0 and index < _tabs.size():
		_tabs[index].grab_focus()


func _step_category(delta: int) -> void:
	if _tabs.is_empty():
		return
	select_category(posmod(_current + delta, _tabs.size()))


func get_active_tab() -> InkButton:
	return _tabs[_current]


func handle_cancel() -> bool:
	if _listening:
		_listening.stop_listening()
		return true
	return false


func is_listening() -> bool:
	return _listening != null


func _add_category(index: int) -> void:
	var tab: InkButton = InkButton.new()
	tab.skin = panel_style.skin
	tab.text = CATEGORIES[index]["title"]
	tab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_choices.add_child(tab)
	tab.theme = panel_style.tab_theme()
	tab.mouse_entered.connect(_hover_tab.bind(tab))
	tab.focus_entered.connect(_show_category.bind(index))
	_tabs.append(tab)

	# Mỗi thẻ giữ vùng cuộn riêng để danh sách phím không đẩy trang khác.
	var sheet: ScrollContainer = ScrollContainer.new()
	sheet.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sheet.follow_focus = true
	panel_style.apply_scrollbar(sheet.get_v_scroll_bar())
	_holder.add_child(sheet)
	_sheets.append(sheet)
	var margin: MarginContainer = MarginContainer.new()
	margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	margin.size_flags_vertical = Control.SIZE_EXPAND_FILL
	margin.add_theme_constant_override(&"margin_left", panel_style.row_padding)
	margin.add_theme_constant_override(&"margin_right", panel_style.row_padding)
	sheet.add_child(margin)
	var page: VBoxContainer = VBoxContainer.new()
	page.alignment = BoxContainer.ALIGNMENT_CENTER
	page.add_theme_constant_override(&"separation", panel_style.row_gap)
	margin.add_child(page)
	_pages.append(page)
	call(CATEGORIES[index]["build"], page)


func _fit_sheets() -> void:
	# Tách kích thước khỏi offset do tween để không cộng dồn bề rộng lúc mở.
	for sheet: ScrollContainer in _sheets:
		sheet.size = _holder.size


func _hover_tab(tab: InkButton) -> void:
	if not _listening:
		tab.grab_focus()


func _show_category(index: int) -> void:
	var previous: int = _current
	_current = index
	_description.text = ""
	_last_row = null
	_link_focus(index)
	if previous == index:
		if not _turn or not _turn.is_running():
			_reset_motion()
		return
	sound_requested.emit(&"page")
	if _turn:
		_turn.kill()
	if _stroke:
		_stroke.kill()
	var duration: float = panel_style.tab_time
	if duration <= 0.0:
		_reset_motion()
		return
	var incoming: ScrollContainer = _sheets[index]
	var outgoing: ScrollContainer = _sheets[previous]
	# Nếu bấm tiếp giữa nhịp tan, giữ lại tờ đang thấy rõ nhất.
	for sheet: ScrollContainer in _sheets:
		if sheet != incoming and sheet.visible and sheet.modulate.a > outgoing.modulate.a:
			outgoing = sheet
	var reversing: bool = incoming.visible and incoming.modulate.a > 0.0
	# Chuyển quyền nhận phím ngay, kể cả khi trang cũ vẫn đang tan.
	for sheet: ScrollContainer in _sheets:
		sheet.visible = sheet == outgoing or sheet == incoming
		_set_interactive(sheet, sheet == incoming)
	var offset: float = signi(index - previous) * panel_style.tab_travel
	var leave: float = duration * panel_style.exit_fraction * outgoing.modulate.a
	var enter: float = duration - leave
	if not reversing:
		incoming.modulate.a = 0.0
		incoming.position.x = offset
	_turn = create_tween().set_parallel().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	_turn.tween_property(outgoing, ^"position:x", -offset, leave)
	_turn.tween_property(outgoing, ^"modulate:a", 0.0, leave)
	_turn.tween_callback(outgoing.hide).set_delay(leave)
	var delay: float = 0.0 if reversing else leave * panel_style.overlap_start
	_turn.tween_property(incoming, ^"modulate:a", 1.0, enter).set_delay(delay)
	_turn.tween_property(incoming, ^"position:x", 0.0, duration - delay).set_delay(delay)
	_stroke = create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_stroke.tween_property(_brush, ^"position", _brush_target(), duration)


func _set_interactive(sheet: ScrollContainer, enabled: bool) -> void:
	sheet.mouse_behavior_recursive = Control.MOUSE_BEHAVIOR_INHERITED if enabled else Control.MOUSE_BEHAVIOR_DISABLED
	sheet.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_INHERITED if enabled else Control.FOCUS_BEHAVIOR_DISABLED


func _brush_target() -> Vector2:
	var tab: InkButton = get_active_tab()
	return Vector2(tab.position.x + (tab.size.x - _brush.size.x) * 0.5, _choices.size.y)


func _place_brush() -> void:
	if not _stroke or not _stroke.is_running():
		_brush.position = _brush_target()


func _reset_motion() -> void:
	if not is_visible_in_tree() and _listening:
		_listening.stop_listening()
	if _turn:
		_turn.kill()
	if _stroke:
		_stroke.kill()
	for i: int in _sheets.size():
		var sheet: ScrollContainer = _sheets[i]
		sheet.visible = i == _current
		sheet.position.x = 0.0
		sheet.modulate.a = 1.0
		_set_interactive(sheet, i == _current)
	_place_brush()


## Bấm xuống từ hàng mục vào dòng đầu của mục đang chọn, bấm lên từ dòng đầu về đúng mục đó
## (để mặc Godot đoán theo vị trí thì có lúc nhảy thẳng xuống nút Quay lại bên dưới khung)
func _link_focus(index: int) -> void:
	var first: Control = _first_focus(_pages[index])
	if first == null:
		return
	for tab: InkButton in _tabs:
		tab.focus_neighbor_bottom = tab.get_path_to(first)
	first.focus_neighbor_top = first.get_path_to(_tabs[index])


func _first_focus(page: VBoxContainer) -> Control:
	for child: Node in page.get_children():
		if child is SettingRow:
			return (child as SettingRow).get_focus_control()
		if child is Control and (child as Control).focus_mode != Control.FOCUS_NONE:
			return child as Control
	return null


func _refresh_rows() -> void:
	for page: VBoxContainer in _pages:
		for row: Node in page.get_children():
			if row is SettingRow:
				(row as SettingRow).refresh()
	if is_instance_valid(_last_row) and _last_row.is_visible_in_tree():
		_description.text = _last_row.description
		row_focused.emit(_last_row.title, _last_row.description)


func _add_row(page: VBoxContainer, row: SettingRow, row_title: String, row_description: String) -> void:
	page.add_child(row)
	row.setup(row_title, row_description, panel_style)
	row.focused.connect(_on_row_focused)
	row.activated.connect(_on_row_activated)


func _on_row_activated(_row: SettingRow) -> void:
	sound_requested.emit(&"option")


func _on_row_focused(row: SettingRow) -> void:
	if _last_row != row:
		sound_requested.emit(&"move")
	_last_row = row
	_description.text = row.description
	row_focused.emit(row.title, row.description)


func _build_audio(page: VBoxContainer) -> void:
	_add_row(page, SliderRow.new(&"master_volume"), "Âm lượng tổng", "Âm lượng của toàn bộ trò chơi.")
	_add_row(page, SliderRow.new(&"music_volume"), "Nhạc nền", "Nhạc nền ở menu và trong khi chơi.")
	_add_row(page, SliderRow.new(&"sfx_volume"), "Hiệu ứng âm thanh", "Tiếng đánh, kỹ năng, giao diện.")


func _build_display(page: VBoxContainer) -> void:
	_add_row(page, ToggleRow.new(&"fullscreen"), "Toàn màn hình", "Chơi toàn màn hình hoặc trong cửa sổ.")
	_add_row(page, ToggleRow.new(&"vsync"), "Đồng bộ dọc (VSync)", "Chống xé hình; tắt nếu thấy trễ phím.")
	_add_row(page, SliderRow.new(&"screen_shake"), "Rung màn hình", "Độ rung khi đánh trúng, bị đánh, nổ. 0% là tắt rung.")


func _build_controls(page: VBoxContainer) -> void:
	for action: StringName in Settings.DEFAULTS.rebindable_actions:
		if not InputMap.has_action(action):
			continue
		var row: KeybindRow = KeybindRow.new(action)
		_add_row(page, row, Settings.DEFAULTS.rebindable_actions[action], "Enter hoặc click rồi nhấn phím mới. Esc để huỷ. Phím đã dùng cho việc khác sẽ đổi chỗ cho nhau.")
		row.listening_changed.connect(_on_listening_changed)
	var reset: InkButton = panel_style.make_value_button()
	reset.text = "Khôi phục phím mặc định"
	reset.add_theme_font_size_override(&"font_size", panel_style.row_font)
	reset.focus_entered.connect(_clear_description)
	reset.pressed.connect(_on_reset_bindings)
	page.add_child(reset)


func _build_gamepad(page: VBoxContainer) -> void:
	_add_row(page, ChoiceRow.new(&"gamepad_aim_mode", Settings.DEFAULTS.gamepad_aim_modes), "Kiểu ngắm kỹ năng", "Chọn cách ngắm kỹ năng trên tay cầm: tung ngay theo cần phải hoặc giữ ngắm rồi thả.")
	_add_row(page, ToggleRow.new(&"gamepad_dpad_move"), "Di chuyển bằng D-Pad", "Cho phép dùng 4 nút D-Pad để di chuyển bên cạnh cần trái.")
	_add_row(page, SliderRow.new(&"gamepad_rumble"), "Rung tay cầm", "Độ mạnh rung tay cầm khi đánh trúng, bị đánh, nổ. 0% là tắt rung.")
	for action: StringName in Settings.DEFAULTS.gamepad_rebindable_actions:
		if not InputMap.has_action(action):
			continue
		var row: KeybindRow = KeybindRow.new(action, true)
		_add_row(page, row, Settings.DEFAULTS.gamepad_rebindable_actions[action], "Enter / A hoặc click rồi nhấn nút tay cầm mới. Start / Esc để huỷ.")
		row.listening_changed.connect(_on_listening_changed)
	var reset: InkButton = panel_style.make_value_button()
	reset.text = "Khôi phục tay cầm mặc định"
	reset.add_theme_font_size_override(&"font_size", panel_style.row_font)
	reset.focus_entered.connect(_clear_description)
	reset.pressed.connect(_on_reset_gamepad_bindings)
	page.add_child(reset)


func _build_language(page: VBoxContainer) -> void:
	_add_row(page, ChoiceRow.new(&"locale", Settings.DEFAULTS.languages), "Ngôn ngữ", "Chọn ngôn ngữ hiển thị của trò chơi.")


func _on_listening_changed(row: KeybindRow, listening: bool) -> void:
	if listening:
		if _listening and _listening != row:
			_listening.stop_listening()
		_listening = row
		sound_requested.emit(&"option")
	elif _listening == row:
		_listening = null


func _clear_description() -> void:
	_last_row = null
	_description.text = ""


func _on_reset_bindings() -> void:
	if _listening:
		_listening.stop_listening()
	Settings.reset_bindings()
	sound_requested.emit(&"option")


func _on_reset_gamepad_bindings() -> void:
	if _listening:
		_listening.stop_listening()
	Settings.reset_gamepad_bindings()
	sound_requested.emit(&"option")
