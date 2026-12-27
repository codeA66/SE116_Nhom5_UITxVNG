extends CanvasLayer
## Autoload "PauseMenu": Esc khi đang chơi dừng hẳn game (get_tree().paused) và mở menu tạm dừng:
## Tiếp tục / Cài đặt / Sổ hướng dẫn / Về menu chính / Thoát game.
## Là autoload nên nhận Esc SAU mọi thứ trong khu (popup hướng dẫn, hội thoại, màn Tab dùng Esc trước rồi đánh dấu đã xử lý).
## Chỉ mở trong khu chơi (ZoneRoot), không đang chuyển cảnh, và Player đang được điều khiển hoặc đang ở đoạn bỏ qua được
## (cắt cảnh trong ký ức khoá điều khiển nhưng vẫn phải tạm dừng, bỏ qua được).
## Mỗi màn con (danh sách, cài đặt, xác nhận) là một node trong Views; thêm màn = thêm node + một mục trong _views.

signal opened
signal closed

const MAIN_MENU: String = "res://ui/menus/main/main_menu.tscn"
const SFX_OPEN: AudioStream = preload("res://assets/audio/sfx/system/ui_overlay/ui_pause_open.ogg")
const SFX_CLOSE: AudioStream = preload("res://assets/audio/sfx/system/ui_overlay/ui_pause_close.ogg")
const SFX_HOVER: AudioStream = preload("res://assets/audio/sfx/system/ui_core/ui_hover.ogg")
const SFX_CONFIRM: AudioStream = preload("res://assets/audio/sfx/system/ui_core/ui_click_confirm.ogg")
const SFX_BACK: AudioStream = preload("res://assets/audio/sfx/system/ui_core/ui_cancel_back.ogg")
const SFX_TAB: AudioStream = preload("res://assets/audio/sfx/system/ui_core/ui_tab_switch.ogg")
const SFX_OPTION: AudioStream = preload("res://assets/audio/sfx/system/ui_settings/ui_choose_option.ogg")

@export_group("Điều khiển")
@export var pause_action: StringName = &"pause"
@export_group("Chuyển trang")
@export_range(0.0, 0.14, 0.005) var wash_opacity: float = 0.065
@export_range(0.05, 1.0, 0.01) var fade_time: float = 0.18
@export_range(0.0, 60.0, 1.0) var slide: float = 14.0

var is_open: bool = false

var _confirm_action: Callable
var _tween: Tween
var _entrance: Tween
var _selection: Tween
var _skin: UiSkin
var _views: Dictionary[StringName, Control] = {}
var _current_view: StringName = &""
var _suppress_focus_until_ms: int = 0
var _touch_skin: UiSkin
var _touch_backing: StyleBoxTexture
## Phần nút lớn thêm ở chế độ chạm
var _action_growth: Vector2 = Vector2.ZERO
## Đoạn đang chơi bỏ qua được (ký ức...), chỉ có trong lúc menu mở
var _skip_source: Node

@onready var _root: Control = $Root
@onready var _dim: ColorRect = $Root/Dim
@onready var _settings_dim: Color = _dim.color
@onready var _paper: InkPanel = $Root/Views/List/Paper
@onready var _dialog_paper: InkPanel = $Root/Views/Confirm/Paper
@onready var _rule: InkPanel = $Root/Views/List/Items/Divider
@onready var _dialog_rule: InkPanel = $Root/Views/Confirm/Box/Divider
@onready var _list: Control = $Root/Views/List
@onready var _settings_paper: InkPanel = $Root/Views/Settings/Paper
@onready var _settings_rule: InkPanel = $Root/Views/Settings/Divider
@onready var _settings_view: Control = $Root/Views/Settings
@onready var _confirm_view: Control = $Root/Views/Confirm
@onready var _resume: InkButton = $Root/Views/List/Items/Resume
@onready var _skip: InkButton = $Root/Views/List/Items/Skip
@onready var _settings: InkButton = $Root/Views/List/Items/Settings
@onready var _tutorials: InkButton = $Root/Views/List/Items/Tutorials
@onready var _to_title: InkButton = $Root/Views/List/Items/ToTitle
@onready var _quit: InkButton = $Root/Views/List/Items/Quit
@onready var _panel: SettingsPanel = $Root/Views/Settings/Panel
@onready var _settings_back: InkButton = $Root/Views/Settings/Back
@onready var _question: Label = $Root/Views/Confirm/Box/Question
@onready var _warning: Label = $Root/Views/Confirm/Box/Warning
@onready var _no: InkButton = $Root/Views/Confirm/Box/Buttons/No
@onready var _yes: InkButton = $Root/Views/Confirm/Box/Buttons/Yes
@onready var _actions: Array[InkButton] = [_resume, _skip, _settings, _tutorials, _to_title, _quit]
@onready var _sound: AudioStreamPlayer = get_node_or_null(^"Sound") as AudioStreamPlayer
@onready var _items: VBoxContainer = $Root/Views/List/Items
@onready var _desktop_action_size: Vector2 = _resume.custom_minimum_size
@onready var _desktop_dialog_size: Vector2 = _no.custom_minimum_size
@onready var _desktop_paper_size: Vector2 = _paper.size
@onready var _desktop_items_size: Vector2 = _items.size
@onready var _desktop_back_size: Vector2 = _settings_back.size
@onready var _desktop_back_bottom: float = _settings_back.offset_bottom


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_views = {&"list": _list, &"settings": _settings_view, &"confirm": _confirm_view}
	_root.visible = false
	_skin = _paper.skin
	# Danh sách giữ skin của menu chính, chỉ nền giấy tối và tranh mờ hơn.
	var dark: UiSkin = _skin.duplicate(false) as UiSkin
	dark.use_dark_modal = true
	dark.landscape_opacity = wash_opacity
	_paper.skin = dark
	_rule.skin = dark
	_list.theme = _skin.base_theme
	for sheet: InkPanel in [_settings_paper, _dialog_paper]:
		sheet.skin = sheet.skin.quiet(wash_opacity)
	_confirm_view.theme = _dialog_paper.skin.panel_theme(true)
	_settings_view.theme = _settings_paper.skin.panel_theme(true)
	_yes.focus_entered.connect(_mark_exit)
	for view: Control in _views.values():
		view.visible = false
	_resume.pressed.connect(_resume_now)
	_skip.pressed.connect(_select.bind(_skip, _skip_now))
	_settings.pressed.connect(_select.bind(_settings, _show_view.bind(&"settings")))
	_tutorials.pressed.connect(_open_tutorials)
	_to_title.pressed.connect(_select.bind(_to_title, _ask.bind("Về menu chính?", _go_to_title)))
	_quit.pressed.connect(_select.bind(_quit, _ask.bind("Thoát game?", _quit_game)))
	_settings_back.pressed.connect(_on_settings_back_pressed)
	_no.pressed.connect(_on_back_pressed)
	_yes.pressed.connect(_on_confirm)
	for btn: InkButton in _actions:
		btn.focus_entered.connect(_on_button_focused)
	for btn: InkButton in [_settings_back, _no, _yes]:
		btn.focus_entered.connect(_on_button_focused)
	if _panel != null:
		_panel.sound_requested.connect(_on_settings_sound)
	TouchControls.mode_changed.connect(_apply_touch_mode)
	if TouchControls.is_touch_mode():
		_apply_touch_mode(true)


func _apply_touch_mode(touch: bool) -> void:
	# Tách bảng màu để nút màn chính không đổi khi người chơi chạm màn hình.
	if touch and _touch_skin == null:
		_touch_skin = _skin.duplicate(false) as UiSkin
		_touch_skin.muted = _skin.ink
		_touch_skin.swipe_offset = Vector2.ZERO
		_touch_skin.swipe_min_ratio = Vector2.ONE
		_touch_skin.swipe_max_ratio = Vector2.ONE
		_touch_backing = StyleBoxTexture.new()
		_touch_backing.texture = _skin.hover_swipe
		# Đổi nét mực đen sang màu giấy, giữ nguyên rìa khô và độ trong.
		_touch_backing.modulate_color = _skin.paper / _skin.ink * (1.0 + _skin.press_brighten)
	var extent: Vector2 = _desktop_action_size
	if touch:
		extent = (_skin.action_backing + Vector2(_skin.lantern_size.x, 0)).clamp(_desktop_action_size, _skin.option_max)
	for button: InkButton in _actions:
		button.skin = _touch_skin if touch else _skin
		button.custom_minimum_size = extent
		button.flat = not touch
		if touch:
			button.add_theme_stylebox_override(&"normal", _touch_backing)
		else:
			button.remove_theme_stylebox_override(&"normal")
		button.queue_redraw()
	var extra: Vector2 = extent - _desktop_action_size
	_action_growth = extra
	_layout_sheet()
	for button: InkButton in [_no, _yes]:
		button.custom_minimum_size = _desktop_dialog_size + extra
	_settings_back.size = _desktop_back_size + extra
	_settings_back.position.x = (_settings_view.size.x - _settings_back.size.x) * 0.5
	# Giữ mép dưới, nút cao thêm về phía trên để không đè lên viền giấy
	_settings_back.offset_bottom = _desktop_back_bottom
	_settings_back.offset_top = _desktop_back_bottom - _desktop_back_size.y - extra.y


## Tờ giấy cao theo số nút đang hiện: nút bỏ qua chỉ có khi đang ở đoạn bỏ qua được
func _layout_sheet() -> void:
	var growth: Vector2 = Vector2(_action_growth.x, 0.0)
	for button: InkButton in _actions:
		if button.visible:
			growth.y += _action_growth.y
	if _skip.visible:
		growth.y += _desktop_action_size.y + _items.get_theme_constant(&"separation")
	_paper.size = _desktop_paper_size + growth
	_paper.position = (_list.size - _paper.size) * 0.5
	_items.size = _desktop_items_size + growth
	_items.position = (_list.size - _items.size) * 0.5


## Khu nào có đoạn bỏ qua được thì node của nó vào group MemoryPortal.SKIP_GROUP (can_skip, skip, get_skip_label)
func _refresh_skip() -> void:
	_skip_source = _find_skip_source()
	if _skip_source != null:
		_skip.text = _skip_source.call(&"get_skip_label")
		# InkButton tự vẽ chữ, chỉ đo lại khi đổi cỡ hoặc đổi ngôn ngữ
		_skip.notification(NOTIFICATION_TRANSLATION_CHANGED)
	_skip.visible = _skip_source != null
	_layout_sheet()


func _find_skip_source() -> Node:
	for source: Node in get_tree().get_nodes_in_group(MemoryPortal.SKIP_GROUP):
		if source.call(&"can_skip"):
			return source
	return null


func _skip_now() -> void:
	close()
	if is_instance_valid(_skip_source):
		_skip_source.call(&"skip")


func _unhandled_input(event: InputEvent) -> void:
	if not is_open:
		if event.is_action_pressed(pause_action) and _can_open():
			get_viewport().set_input_as_handled()
			open()
		return
	if event.is_action_pressed(&"ui_cancel") or event.is_action_pressed(pause_action):
		get_viewport().set_input_as_handled()
		_go_back()


func open() -> void:
	if is_open:
		return
	is_open = true
	TouchControls.push_menu(self)
	get_tree().paused = true
	_root.mouse_behavior_recursive = Control.MOUSE_BEHAVIOR_INHERITED
	_root.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_INHERITED
	if not _root.visible:
		_root.modulate.a = 0.0
	_root.visible = true
	_current_view = &""
	_refresh_skip()
	_animate(1.0)
	_play_ui(SFX_OPEN)
	_show_view(&"list")
	opened.emit()


func close() -> void:
	if not is_open:
		return
	is_open = false
	TouchControls.pop_menu(self)
	_stop_motion()
	get_viewport().gui_release_focus()
	# Menu còn hiện trong nhịp mờ cuối nhưng người chơi đã được điều khiển.
	_root.mouse_behavior_recursive = Control.MOUSE_BEHAVIOR_DISABLED
	_root.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_DISABLED
	get_tree().paused = false
	_animate(0.0)
	_play_ui(SFX_CLOSE)
	closed.emit()


func _can_open() -> bool:
	if not get_tree().current_scene is ZoneRoot or SceneManager.is_busy() or get_tree().paused:
		return false
	var player: Player = get_tree().current_scene.get_node_or_null(^"Player") as Player
	return player != null and (player.controls_enabled or _find_skip_source() != null)


## Esc: ở màn con thì về danh sách, ở danh sách thì tiếp tục chơi. Đang chờ phím mới thì chỉ huỷ chờ
func _go_back() -> void:
	if _current_view == &"settings" and _panel.handle_cancel():
		_play_ui(SFX_OPTION, 0.04)
		return
	if _current_view == &"list":
		close()
	else:
		_play_ui(SFX_OPTION if _current_view == &"settings" else SFX_BACK, 0.04 if _current_view == &"settings" else 0.0)
		_show_view(&"list")


func _show_view(view: StringName) -> void:
	if not is_open:
		return
	_suppress_focus_until_ms = Time.get_ticks_msec() + 80
	_stop_motion()
	var previous: StringName = _current_view
	_current_view = view
	for key: StringName in _views:
		_views[key].visible = key == view
	_entrance = create_tween().set_parallel().set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	var page: Control = _views[view]
	var shade: Color = _settings_dim if view == &"settings" else Color(_skin.night, _skin.dim_amount)
	if previous == &"":
		_dim.color = shade
	else:
		_entrance.tween_property(_dim, ^"color", shade, fade_time)
	_entrance.tween_property(page, ^"position:y", 0.0, fade_time).from(slide)
	_entrance.tween_property(page, ^"modulate:a", 1.0, fade_time).from(0.0)
	match view:
		&"list":
			_reveal_paper(_paper, _rule)
			for i: int in _actions.size():
				var item: InkButton = _actions[i]
				item.reset_feedback()
				_entrance.tween_property(item, ^"modulate:a", 1.0, fade_time).from(0.0).set_delay(i * _skin.stagger)
			# Quay về từ Cài đặt thì con trỏ đứng lại ở Cài đặt
			(_settings if previous == &"settings" else _resume).grab_focus.call_deferred()
		&"settings":
			_reveal_paper(_settings_paper, _settings_rule)
			_panel.focus_default.call_deferred()
		&"confirm":
			_reveal_paper(_dialog_paper, _dialog_rule)
			_no.grab_focus.call_deferred()


## Hỏi lại trước khi rời màn chơi: tiến trình chỉ được lưu ở checkpoint
func _ask(question: String, action: Callable) -> void:
	_question.text = question
	_warning.text = "Tiến trình từ checkpoint gần nhất sẽ không được lưu."
	_confirm_action = action
	_show_view(&"confirm")


func _on_confirm() -> void:
	if is_open and _current_view == &"confirm" and _confirm_action.is_valid():
		_play_ui(SFX_CONFIRM, 0.04)
		_confirm_action.call()


func _go_to_title() -> void:
	close()
	_root.visible = false
	get_tree().change_scene_to_file(MAIN_MENU)


func _quit_game() -> void:
	get_tree().quit()


func _open_tutorials() -> void:
	if not is_open:
		return
	_play_ui(SFX_CONFIRM, 0.04)
	var inventory: InventoryMenu = get_tree().get_first_node_in_group(InventoryMenu.GROUP) as InventoryMenu
	close()
	if inventory:
		inventory.open_to_page_type(TutorialsPage)


func _on_back_pressed() -> void:
	_play_ui(SFX_BACK)
	_show_view(&"list")


func _on_settings_back_pressed() -> void:
	_play_ui(SFX_OPTION, 0.04)
	_show_view(&"list")


func _on_button_focused() -> void:
	if is_open and Time.get_ticks_msec() >= _suppress_focus_until_ms:
		_play_ui(SFX_HOVER, 0.06)


func _on_settings_sound(kind: StringName) -> void:
	if not is_open:
		return
	match kind:
		&"move":
			_play_ui(SFX_HOVER, 0.06)
		&"page":
			_play_ui(SFX_TAB, 0.05)
		&"option":
			_play_ui(SFX_OPTION, 0.04)
		&"confirm":
			_play_ui(SFX_CONFIRM, 0.04)


func _mark_exit() -> void:
	var red: StyleBox = _yes.get_theme_stylebox(&"pressed")
	_yes.add_theme_stylebox_override(&"normal", red)
	_yes.add_theme_stylebox_override(&"hover", red)


func _reveal_paper(paper: InkPanel, rule: InkPanel) -> void:
	# Mở giấy từ giữa, chữ và vùng bấm giữ nguyên kích thước.
	paper.pivot_offset = paper.size * 0.5
	_entrance.tween_property(paper, ^"scale:y", 1.0, fade_time).from(_skin.press_scale.y)
	_entrance.tween_property(rule, ^"reveal", 1.0, _skin.swipe_time * _skin.stroke_time_ratio).from(0.0)


func _stop_motion() -> void:
	if _entrance:
		_entrance.kill()
	if _selection:
		_selection.kill()
		_selection = null


func _resume_now() -> void:
	if is_open:
		# Trả điều khiển ngay, nhịp nhấn vẫn chạy khi giấy mờ đi.
		_resume.play_feedback(0, fade_time)
		close()


func _select(selected: InkButton, action: Callable) -> void:
	if not is_open or _selection or _current_view != &"list":
		return
	_play_ui(SFX_CONFIRM, 0.04)
	if _entrance:
		_entrance.kill()
	_list.modulate.a = 1.0
	_list.position.y = 0.0
	_paper.scale = Vector2.ONE
	_rule.reveal = 1.0
	for item: InkButton in _actions:
		item.modulate.a = 1.0
		item.play_feedback(item.get_index() - selected.get_index(), _skin.confirm_time)
	# Giữ nền tối suốt lúc thay giấy, tránh lóe cảnh phía sau.
	var dissolve: float = minf(_skin.return_time, _skin.confirm_time)
	var delay: float = _skin.confirm_time - dissolve
	_selection = create_tween().set_parallel().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	_selection.tween_property(_dim, ^"color:a", _skin.overlay_dim, dissolve).set_delay(delay)
	_selection.tween_property(_list, ^"modulate:a", 0.0, dissolve).set_delay(delay)
	_selection.chain().tween_callback(action)


func _animate(target: float) -> void:
	if _tween:
		_tween.kill()
	_tween = create_tween().set_parallel().set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	_tween.tween_property(_root, ^"modulate:a", target, fade_time)
	if target <= 0.0:
		_tween.tween_property(_views[_current_view], ^"position:y", slide, fade_time)
		_tween.chain().tween_callback(_root.hide)


func _play_ui(stream: AudioStream, pitch_jitter: float = 0.0) -> void:
	if _sound == null or stream == null:
		return
	_sound.stream = stream
	_sound.pitch_scale = randf_range(1.0 - pitch_jitter, 1.0 + pitch_jitter) if pitch_jitter > 0.0 else 1.0
	_sound.play()
