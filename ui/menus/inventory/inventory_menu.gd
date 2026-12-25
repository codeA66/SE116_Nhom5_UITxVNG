class_name InventoryMenu
extends Control
## Màn đồ của nhân vật, một tầng trang (kiểu Hollow Knight): bên trái là nội dung trang, bên phải là bảng chi tiết dùng chung.
## - Tab: các trang dưới TabPages (Bùa, Vật phẩm, Nguyên tố), đổi trang bằng Z / C.
## - H: Sổ tay mở riêng (các trang dưới HelpPages), không lẫn vào vòng trang của Tab.
## Cài đặt / thoát game chỉ nằm ở menu tạm dừng (Esc). Thêm trang = thêm MenuPage vào TabPages, không sửa file này.
## Mở là dừng game, đóng là chạy lại ngay (nhịp mờ lúc đóng không giữ người chơi). Thứ khác đang dừng game thì màn này không đụng.
## Đang mở thì Player bỏ qua nút đánh (chuột trái cũng là nút chọn).

signal opened
signal closed

## TAB: vòng trang đồ (Tab). HELP: Sổ tay (H)
enum Mode {
	TAB = 0,
	HELP = 1,
}

const GROUP := &"inventory_menu"
const PANEL_BODY_Z_INDEX: int = 1
const FOCUS_MARK_INSET: float = 2.0
const FOCUS_MARK_MAX_HALF_HEIGHT: float = 19.0
const FOCUS_MARK_TILE_RATIO: float = 0.22
const FOCUS_MARK_TIME_RATIO: float = 0.85

@export var player: Player
@export var toggle_action: StringName = &"inventory"
@export var help_action: StringName = &"help"
@export var previous_page_action: StringName = &"menu_prev_page"
@export var next_page_action: StringName = &"menu_next_page"
@export var style: InventoryStyle = preload("res://resources/ui/inventory_style.tres")
@export_range(0.0, 1.0, 0.01) var open_reveal_time: float = 0.18
## Dừng game trong lúc màn này mở
@export var pause_game: bool = true
## Tiền hiện ở góc dưới phải (chỉ hiện ở màn Tab, không hiện ở Sổ tay)
@export var currency: CurrencyData = preload("res://resources/player/currency/soul_jade.tres")

var _mode: Mode = Mode.TAB
var _tab_pages: Array[MenuPage] = []
var _help_pages: Array[MenuPage] = []
var _tab_page_index: int = 0
var _help_page_index: int = 0

var _tween: Tween
var _page_tween: Tween
var _closing: bool = false
## Chính màn này đang dừng game (để không bỏ nhầm lệnh dừng của thứ khác)
var _paused_by_me: bool = false
var _open_amount: float = 0.0
var _lit_tile: MenuTile
var _turn_amount: float = 1.0
var _turn_direction: int = 0
var _pending_page: MenuPage
var _exit_start: Vector2
var _page_pose: Vector2 = Vector2(0.0, 1.0)
var _focus_tween: Tween
var _focus_tile: MenuTile
var _focus_scroll: ScrollContainer
var _focus_mark_progress: float = 0.0
var _backdrop_edge: float
var _backdrop_reveal: float
## Cụm [ô phím + chữ] ở chân màn: tạo một lần, mỗi lần đổi màn chỉ đổi chữ và ẩn / hiện (không tạo node mới)
var _footer_keys: Array[KeyGlyph] = []
var _footer_labels: Array[Label] = []

@onready var _backdrop: ColorRect = $Backdrop
@onready var _backdrop_material: ShaderMaterial = _backdrop.material as ShaderMaterial
@onready var _charm_frame: CornerFrame = $CharmFrame
@onready var _header: Control = $Header
@onready var _tabs: PageTabs = $Header/Tabs
## Icon ngọc + số (dùng chung bộ đếm của HUD), tự cập nhật qua signal tiền
@onready var _currency_counter: CurrencyCounter = $Currency
@onready var _body: PanelContainer = $Body
@onready var _body_origin: Vector2 = Vector2(_body.offset_left, _body.offset_top)
@onready var _columns: HBoxContainer = $Body/Columns
@onready var _body_default: StyleBox = _body.get_theme_stylebox(&"panel")
@onready var _column_gap_default: int = _columns.get_theme_constant(&"separation")
@onready var _page_holder: Control = $Body/Columns/Pages
@onready var _tab_page_holder: Control = $Body/Columns/Pages/TabPages
@onready var _help_page_holder: Control = $Body/Columns/Pages/HelpPages
@onready var _focus_mark: Control = $Body/Columns/Pages/FocusMark
@onready var _detail: DetailPanel = $Body/Columns/Detail
@onready var _action_row: HBoxContainer = $Body/Columns/Detail/HintRow
@onready var _footer: HBoxContainer = $Footer
@onready var _footer_top: float = _footer.offset_top
@onready var _footer_bottom: float = _footer.offset_bottom
@onready var _sound: AudioStreamPlayer = $Sound


func _ready() -> void:
	# Menu tạm dừng tìm màn Tab qua nhóm này để mở thẳng Sổ hướng dẫn
	add_to_group(GROUP)
	visible = false
	mouse_filter = Control.MOUSE_FILTER_STOP
	theme = style.skin.base_theme
	_currency_counter.theme = theme
	_charm_frame.configure(style)
	_backdrop_edge = float(_backdrop_material.get_shader_parameter(&"edge_strength"))
	_set_backdrop_reveal(0.0)
	_focus_mark.draw.connect(_draw_focus_mark)
	
	_tabs.configure(style, previous_page_action, next_page_action)
	_tabs.previous_requested.connect(_change_page.bind(-1))
	_tabs.next_requested.connect(_change_page.bind(1))
	_tabs.page_requested.connect(_go_to_page)
	
	_detail.configure(style)
	_footer.add_theme_constant_override(&"separation", style.footer_gap)
	_refresh_footer()
	# Chạm màn / dùng lại bàn phím lúc túi đang mở: đổi chân màn giữa gợi ý phím và gợi ý chạm (có nút Đóng)
	TouchControls.mode_changed.connect(_on_input_mode)
	_action_row.gui_input.connect(_on_touch_action)
	
	_setup_pages_in_holder(_tab_page_holder, _tab_pages)
	_setup_pages_in_holder(_help_page_holder, _help_pages)
	
	for progress_signal: Signal in [GameState.fusion_changed, GameState.progress_changed, GameState.progress_replaced,
			GameState.items_changed, GameState.charms_changed, GameState.tutorials_changed]:
		progress_signal.connect(_refresh_if_open)
	GameState.charm_station_changed.connect(_refresh_if_open.unbind(1))
	GameState.ability_level_changed.connect(_refresh_if_open.unbind(2))
	GameState.currency_changed.connect(_refresh_if_open.unbind(2))
	if player:
		player.weapon_damage_changed.connect(_refresh_if_open)


func _setup_pages_in_holder(holder: Control, target_array: Array[MenuPage]) -> void:
	if holder == null:
		return
	for node in holder.get_children():
		var page := node as MenuPage
		if page == null:
			continue
		page.player = player
		page.setup_style(style)
		page.detail_changed.connect(_show_detail)
		page.tile_focused.connect(_on_tile_focused.bind(page))
		page.sound_requested.connect(_play_sound)
		page.hide()
		target_array.append(page)


func _exit_tree() -> void:
	_release_game()


## Đóng bằng Tab phải đọc trước giao diện: Tab cũng là phím chuyển focus của Godot (ui_focus_next),
## ô đang được chọn trong màn sẽ nuốt mất nếu chờ tới _unhandled_input
func _input(event: InputEvent) -> void:
	if visible and event.is_action_pressed(toggle_action):
		get_viewport().set_input_as_handled()
		if _closing:
			open()
		else:
			close()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(help_action):
		get_viewport().set_input_as_handled()
		if visible and _mode == Mode.HELP:
			close()
		elif player == null or player.controls_enabled:
			open_to_page_type(TutorialsPage)
		return
	if event.is_action_pressed(toggle_action):
		get_viewport().set_input_as_handled()
		# Đang mở thì _input đã đóng (Tab lần nữa luôn đóng, như Esc, ở mục nào cũng vậy)
		if not visible and (player == null or player.controls_enabled):
			open(Mode.TAB)
		return
	# Màn đang đóng thì Esc thuộc về menu tạm dừng (PauseMenu), không mở màn Tab
	if not visible or _closing:
		return
	if event.is_action_pressed(previous_page_action):
		get_viewport().set_input_as_handled()
		_change_page(-1)
	elif event.is_action_pressed(next_page_action):
		get_viewport().set_input_as_handled()
		_change_page(1)
	elif event.is_action_pressed(&"ui_cancel"):
		get_viewport().set_input_as_handled()
		var page := _current_page()
		if page == null or not page.handle_cancel():
			close()


## mode: màn Tab hay Sổ tay; page_index < 0 thì giữ trang đang xem lần trước
func open(mode: Mode = Mode.TAB, page_index: int = -1) -> void:
	if visible and not _closing:
		return
	_closing = false
	mouse_behavior_recursive = Control.MOUSE_BEHAVIOR_INHERITED
	focus_behavior_recursive = Control.FOCUS_BEHAVIOR_INHERITED
	_mode = mode
	if page_index >= 0:
		_set_current_page_index(page_index)
	var available := _current_available_pages()
	if available.is_empty():
		return
	_set_current_page_index(clampi(_get_current_page_index(), 0, available.size() - 1))
	visible = true
	_hold_game()
	if player:
		player.set_attack_blocked_by_ui(true)
	_refresh_header()
	_refresh_footer()
	_reset_turn()
	_show_page(available[_get_current_page_index()])
	_animate_open(true)
	_play_sound(&"open")
	opened.emit()


## Mở menu và nhảy trực tiếp đến trang của kiểu class chỉ định (ví dụ TutorialsPage -> Sổ tay)
func open_to_page_type(target_type: Variant) -> void:
	for mode: Mode in [Mode.TAB, Mode.HELP]:
		var pages := _pages_of(mode)
		for i in pages.size():
			if is_instance_of(pages[i], target_type):
				if not visible or _closing:
					open(mode, i)
				else:
					_switch_mode(mode, i)
				return
	if not visible:
		open(Mode.TAB)


func close() -> void:
	if not visible or _closing:
		return
	_closing = true
	_stop_turn()
	mouse_behavior_recursive = Control.MOUSE_BEHAVIOR_DISABLED
	focus_behavior_recursive = Control.FOCUS_BEHAVIOR_DISABLED
	var page := _current_page()
	if page:
		page.handle_cancel()
	if player:
		player.set_attack_blocked_by_ui(false)
	_reset_focus_mark()
	_detail.release()
	_play_sound(&"close")
	_animate_open(false)
	_release_game()
	closed.emit()


## Chỉ chạy khi game dừng trong lúc đang mở: lúc đóng, phím Tab / H không được mở màn này đè lên menu khác đang dừng game
func _hold_game() -> void:
	if not pause_game or _paused_by_me or get_tree().paused:
		return
	_paused_by_me = true
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().paused = true


func _release_game() -> void:
	if not _paused_by_me:
		return
	_paused_by_me = false
	process_mode = Node.PROCESS_MODE_INHERIT
	get_tree().paused = false


## Trang đang xem (null nếu đang đóng)
func get_current_page() -> MenuPage:
	return _current_page() if visible else null


func _current_page() -> MenuPage:
	var available := _current_available_pages()
	var idx := _get_current_page_index()
	return available[idx] if idx >= 0 and idx < available.size() else null


func _current_available_pages() -> Array[MenuPage]:
	var result: Array[MenuPage] = []
	for page: MenuPage in _pages_of(_mode):
		if page.is_available():
			result.append(page)
	return result


func _pages_of(mode: Mode) -> Array[MenuPage]:
	return _tab_pages if mode == Mode.TAB else _help_pages


func _available_pages() -> Array[MenuPage]:
	return _current_available_pages()


func _get_current_page_index() -> int:
	return _tab_page_index if _mode == Mode.TAB else _help_page_index


func _set_current_page_index(val: int) -> void:
	if _mode == Mode.TAB:
		_tab_page_index = val
	else:
		_help_page_index = val


## Đang mở mà chuyển giữa màn Tab và Sổ tay (ví dụ bấm H khi đang xem Tab)
func _switch_mode(target: Mode, target_page_index: int = -1) -> void:
	if _mode == target and target_page_index < 0:
		return
	_reset_turn()
	var old := _current_page()
	if old:
		old.handle_cancel()
		old.hide()
	_mode = target
	if target_page_index >= 0:
		_set_current_page_index(target_page_index)
	_refresh_header()
	_refresh_footer()
	var available := _current_available_pages()
	if not available.is_empty():
		var idx := clampi(_get_current_page_index(), 0, available.size() - 1)
		_set_current_page_index(idx)
		_show_page(available[idx])
		_present_menu(_open_amount)
	_play_sound(&"page")


## direction -1 = trang trước, 1 = trang sau (vòng tròn trong màn hiện tại)
func _change_page(direction: int) -> void:
	var available: Array[MenuPage] = _current_available_pages()
	if not visible or _closing or available.size() < 2:
		return
	# Nhấn dồn vẫn tính đủ từng bước kể cả lúc chưa thay nội dung.
	var index: int = available.find(_pending_page) if _pending_page else -1
	if index < 0:
		index = _get_current_page_index()
	_turn_to(available[posmod(index + direction, available.size())], direction)


## Bấm icon trang: nhảy thẳng tới trang index (trượt theo chiều đi tới)
func _go_to_page(index: int) -> void:
	var available: Array[MenuPage] = _current_available_pages()
	if not visible or _closing or index < 0 or index >= available.size() or available[index] == (_pending_page if _pending_page else _current_page()):
		return
	var current: int = available.find(_pending_page) if _pending_page else _get_current_page_index()
	_turn_to(available[index], signi(index - current))


func _turn_to(target: MenuPage, direction: int) -> void:
	_play_sound(&"page")
	_turn_direction = direction
	if _pending_page:
		_pending_page = target
		return
	_stop_turn()
	var old: MenuPage = _current_page()
	if old:
		old.handle_cancel()
	_pending_page = target
	_exit_start = _page_pose
	_body.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_DISABLED
	_body.mouse_behavior_recursive = Control.MOUSE_BEHAVIOR_DISABLED
	if style.page_time <= 0.0:
		_set_turn(1.0)
		return
	_page_tween = create_tween()
	_page_tween.tween_method(_set_turn, 0.0, 1.0, style.page_time)


func _stop_turn() -> void:
	if _page_tween:
		_page_tween.kill()
	_pending_page = null
	_body.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_INHERITED
	_body.mouse_behavior_recursive = Control.MOUSE_BEHAVIOR_INHERITED


func _reset_turn() -> void:
	_stop_turn()
	_turn_direction = 0
	_turn_amount = 1.0
	_page_pose = Vector2(0.0, 1.0)


func _set_turn(amount: float) -> void:
	_turn_amount = amount
	var cut: float = clampf(style.turn_out, 0.1, 0.7)
	var travel: float = minf(style.page_slide, size.x * 0.12) * _turn_direction
	if amount < cut:
		var exit: float = smoothstep(0.0, cut, amount)
		_page_pose = _exit_start.lerp(Vector2(-travel * 0.55, 0.0), exit)
	else:
		if _pending_page:
			var available: Array[MenuPage] = _current_available_pages()
			var index: int = available.find(_pending_page)
			_pending_page = null
			_body.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_INHERITED
			_body.mouse_behavior_recursive = Control.MOUSE_BEHAVIOR_INHERITED
			if not available.is_empty():
				index = maxi(index, 0)
				_set_current_page_index(index)
				_show_page(available[index])
		var enter: float = (amount - cut) / (1.0 - cut)
		_page_pose = Vector2(travel * pow(1.0 - enter, 3.0), smoothstep(0.0, 0.75, enter))
	_present_content()


func _show_page(page: MenuPage) -> void:
	_reset_focus_mark()
	_set_page_appearance(page is CharmsPage)
	for other: MenuPage in _tab_pages + _help_pages:
		if other != page:
			other.hide()
	var panel_style: StyleBox = page.get_body_panel_style()
	_body.add_theme_stylebox_override(&"panel", panel_style if panel_style else _body_default)
	# Khung liền che gợi ý tương tác trong cảnh để chữ không đè lên nội dung.
	_body.z_index = PANEL_BODY_Z_INDEX if panel_style else 0
	var column_gap: int = page.get_body_column_gap()
	_columns.add_theme_constant_override(&"separation", column_gap if column_gap >= 0 else _column_gap_default)
	var custom_w: float = page.get_custom_detail_width()
	_detail.custom_minimum_size.x = custom_w if custom_w > 0.0 else style.detail_width
	_detail.set_art_layout(Vector2.ZERO, -1)
	page.configure_detail(_detail)
	page.refresh()
	page.show()
	page.focus_default()
	_refresh_tabs()


func _set_page_appearance(ornamented: bool) -> void:
	_charm_frame.visible = _mode == Mode.TAB
	_detail.set_page_appearance(style, ornamented)
	_set_backdrop_reveal(_backdrop_reveal)


func _animate_open(showing: bool) -> void:
	if _tween:
		_tween.kill()
	var target: float = 1.0 if showing else 0.0
	var duration: float = style.open_time if showing else style.close_time
	_present_menu(_open_amount)
	_tween = create_tween()
	_tween.tween_method(_present_menu, _open_amount, target, maxf(duration, 0.0) * absf(target - _open_amount))
	if not showing:
		_tween.tween_callback(hide)


func _present_menu(amount: float) -> void:
	_open_amount = amount
	var reveal: float = amount * style.open_time / maxf(open_reveal_time, 0.001)
	_set_backdrop_reveal(smoothstep(0.0, 1.0, maxf(amount, reveal)))
	var tab: bool = _mode == Mode.TAB
	var heading: float = smoothstep(0.10, 0.54, amount) if tab else smoothstep(0.06, 0.61, amount)
	_header.position.y = -style.open_lift * (0.32 if tab else 0.55) * (1.0 - heading)
	_header.modulate.a = heading
	_footer.modulate.a = smoothstep(0.64 if tab else 0.46, 1.0, amount)
	_currency_counter.modulate.a = _footer.modulate.a
	_present_content()


func _present_content() -> void:
	# Body nắm cả hai cột. Không dịch các con do HBoxContainer tự xếp lại.
	var tab: bool = _mode == Mode.TAB
	var content: float = smoothstep(0.17, 0.94, _open_amount)
	if tab:
		# Để ô chọn bắt sáng trước khi cả lưới hiện rõ.
		content = 0.22 * smoothstep(0.06, 0.30, _open_amount) + 0.78 * smoothstep(0.30, 0.76, _open_amount)
	_body.position = _body_origin + Vector2(_page_pose.x, (1.0 - content) * style.open_lift * (0.35 if tab else 1.0))
	_body.modulate.a = content * _page_pose.y
	_detail.modulate.a = smoothstep(0.40, 0.90, _open_amount) if tab else 1.0
	_charm_frame.modulate.a = _backdrop_reveal
	_present_selection(content)
	var rule: float = smoothstep(0.15, 0.86, _open_amount)
	_tabs.set_motion(_turn_direction, _turn_amount, rule, _open_amount if tab else 1.0)


func _present_selection(content: float) -> void:
	# Bùa và vật phẩm tự vẽ con trỏ, không gửi tín hiệu của vạch chọn.
	var tile: MenuTile = null
	if _mode == Mode.TAB and not _closing and _turn_direction == 0 and _open_amount < 1.0:
		tile = get_viewport().gui_get_focus_owner() as MenuTile
		if tile and not _page_holder.is_ancestor_of(tile):
			tile = null
	if _lit_tile != tile:
		if is_instance_valid(_lit_tile):
			_lit_tile.set_opening_light(1.0, 1.0)
		_backdrop_material.set_shader_parameter(&"focus_light", Vector4.ZERO)
	_lit_tile = tile
	if tile:
		tile.set_opening_light(_open_amount, content)
		# Vẽ trên nền để ScrollContainer không xén ánh sáng ở hàng đầu.
		var center: Vector2 = _backdrop.get_global_transform().affine_inverse() * tile.get_global_rect().get_center()
		var uv: Vector2 = center / _backdrop.size
		var radius: float = 0.5 * minf(tile.size.x, tile.size.y)
		_backdrop_material.set_shader_parameter(&"focus_light", Vector4(uv.x, uv.y, radius / _backdrop.size.y, _open_amount))


func _set_backdrop_reveal(amount: float) -> void:
	_backdrop_reveal = amount
	_backdrop_material.set_shader_parameter(&"veil", amount if _mode == Mode.TAB else 0.0)
	_backdrop_material.set_shader_parameter(&"base_dim", style.backdrop_dim * amount)
	_backdrop_material.set_shader_parameter(&"edge_strength", _backdrop_edge * amount)
	_backdrop_material.set_shader_parameter(&"blur_lod", style.backdrop_blur * amount)
	_backdrop_material.set_shader_parameter(&"desaturate", style.backdrop_desaturate * amount)


func _on_tile_focused(tile: MenuTile, selection_changed: bool, page: MenuPage) -> void:
	if tile == _focus_tile or not page.is_visible_in_tree() or page != _current_page():
		return
	_reset_focus_mark()
	_focus_tile = tile
	_focus_tile.item_rect_changed.connect(_sync_focus_mark)
	var parent: Node = tile.get_parent()
	while parent != null and parent != page and not parent is ScrollContainer:
		parent = parent.get_parent()
	_focus_scroll = parent as ScrollContainer
	if _focus_scroll:
		_focus_scroll.get_h_scroll_bar().value_changed.connect(_on_focus_scroll_changed)
		_focus_scroll.get_v_scroll_bar().value_changed.connect(_on_focus_scroll_changed)
	_sync_focus_mark()
	_set_focus_mark_progress(0.0 if selection_changed else 1.0)
	if selection_changed:
		_focus_tween = create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		_focus_tween.tween_method(_set_focus_mark_progress, 0.0, 1.0, style.focus_time * FOCUS_MARK_TIME_RATIO)


func _set_focus_mark_progress(amount: float) -> void:
	_focus_mark_progress = amount
	_focus_mark.queue_redraw()


func _draw_focus_mark() -> void:
	if not is_instance_valid(_focus_tile):
		return
	var half_height: float = minf(_focus_tile.size.y * FOCUS_MARK_TILE_RATIO, FOCUS_MARK_MAX_HALF_HEIGHT)
	var reach: float = lerpf(3.0, half_height, _focus_mark_progress)
	_focus_mark.draw_line(Vector2(0.0, -reach), Vector2(0.0, reach), style.accent, 2.0, true)


func _on_focus_scroll_changed(_value: float) -> void:
	# ScrollContainer cập nhật vị trí ô sau khi thanh cuộn phát signal.
	_sync_focus_mark.call_deferred()


func _sync_focus_mark() -> void:
	if not is_instance_valid(_focus_tile) or not _focus_tile.is_visible_in_tree():
		_focus_mark.hide()
		return
	var tile_rect: Rect2 = _focus_tile.get_global_rect()
	var anchor: Vector2 = Vector2(tile_rect.position.x + FOCUS_MARK_INSET, tile_rect.get_center().y)
	_focus_mark.position = _page_holder.get_global_transform().affine_inverse() * anchor
	_focus_mark.visible = not is_instance_valid(_focus_scroll) or _focus_scroll.get_global_rect().has_point(anchor)
	_focus_mark.queue_redraw()


func _reset_focus_mark() -> void:
	if _focus_tween and _focus_tween.is_valid():
		_focus_tween.kill()
	if is_instance_valid(_focus_tile):
		_focus_tile.item_rect_changed.disconnect(_sync_focus_mark)
	if is_instance_valid(_focus_scroll):
		_focus_scroll.get_h_scroll_bar().value_changed.disconnect(_on_focus_scroll_changed)
		_focus_scroll.get_v_scroll_bar().value_changed.disconnect(_on_focus_scroll_changed)
	_focus_tile = null
	_focus_scroll = null
	_focus_mark.hide()


func _refresh_if_open() -> void:
	if not visible or _closing:
		return
	_refresh_header()
	var page := _current_page()
	if page == null or not page.visible:
		_set_current_page_index(0)
		var available := _current_available_pages()
		if not available.is_empty():
			_reset_turn()
			_show_page(available[0])
			_present_content()
		return
	page.refresh()
	_refresh_tabs()


func _refresh_tabs() -> void:
	var titles := PackedStringArray()
	var icons: Array[Texture2D] = []
	for available: MenuPage in _current_available_pages():
		titles.append(available.page_title)
		icons.append(available.page_icon)
	_tabs.show_pages(titles, _get_current_page_index(), icons)


func _refresh_header() -> void:
	if _mode == Mode.TAB:
		_currency_counter.visible = currency != null
	else:
		_currency_counter.visible = false


func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSLATION_CHANGED and is_node_ready():
		_refresh_footer()
		_refresh_if_open.call_deferred()


func _on_input_mode(_touch: bool) -> void:
	_refresh_footer()
	if visible and not _closing:
		var tile: MenuTile = get_viewport().gui_get_focus_owner() as MenuTile
		if tile and _page_holder.is_ancestor_of(tile):
			_show_detail(tile.get_detail())


func _show_detail(entry: DetailEntry) -> void:
	var touch: bool = TouchControls.is_touch_mode()
	var actionable: bool = touch and entry != null and not entry.hint.is_empty() and _mode == Mode.TAB
	_action_row.mouse_filter = Control.MOUSE_FILTER_STOP if actionable else Control.MOUSE_FILTER_IGNORE
	if actionable:
		# Bùa ghi phím ngay trong dòng, trang vũ khí có ô phím riêng.
		entry.hint = entry.hint.trim_prefix(PageTabs.key_name(&"ui_accept")).strip_edges()
		entry.hint_key = ""
	_detail.show_entry(entry)


func _on_touch_action(event: InputEvent) -> void:
	var click: InputEventMouseButton = event as InputEventMouseButton
	if not click or not click.pressed or click.button_index != MOUSE_BUTTON_LEFT:
		return
	if _closing or _pending_page or not TouchControls.is_touch_mode():
		return
	var hit_size: Vector2 = style.action_size.min(_action_row.size)
	if not Rect2((_action_row.size - hit_size) * 0.5, hit_size).has_point(click.position):
		return
	var tile: MenuTile = get_viewport().gui_get_focus_owner() as MenuTile
	if tile and _page_holder.is_ancestor_of(tile) and tile.is_visible_in_tree():
		accept_event()
		tile.activated.emit(tile)


func _refresh_footer() -> void:
	var touch := TouchControls.is_touch_mode()
	var inset: float = (style.rule_insets.y - style.tab_size.y) * 0.5
	var entries: Array[PackedStringArray] = _touch_footer_entries() if touch else _key_footer_entries()
	while _footer_keys.size() < entries.size():
		_add_footer_entry()
	for i in _footer_keys.size():
		var used := i < entries.size()
		var group := _footer_keys[i].get_parent() as HBoxContainer
		group.visible = used
		# Cảm ứng: mục đầu là nút Đóng chạm được (game đang dừng nên nút trên màn không bấm được)
		group.mouse_filter = Control.MOUSE_FILTER_STOP if touch and i == 0 else Control.MOUSE_FILTER_IGNORE
		if used:
			_footer_keys[i].text = entries[i][0]
			_footer_keys[i].visible = not entries[i][0].is_empty()
			_footer_labels[i].text = entries[i][1]
			if i == 0:
				group.custom_minimum_size = style.tab_size if touch else Vector2.ZERO
				group.alignment = BoxContainer.ALIGNMENT_CENTER
				_footer_labels[i].add_theme_font_size_override(&"font_size", style.tab_font if touch else style.key_font)
				_footer_labels[i].add_theme_color_override(&"font_color", style.ink if touch else style.dim)
				group.queue_redraw()
	_footer.offset_bottom = -inset if touch else _footer_bottom
	_footer.offset_top = -inset - style.tab_size.y if touch else _footer_top


## Gợi ý chạm: [chữ trong ô phím, chữ sau]; mục đầu luôn là nút Đóng
func _touch_footer_entries() -> Array[PackedStringArray]:
	var entries: Array[PackedStringArray] = [PackedStringArray(["", "×  " + tr("Đóng")])]
	entries.append(PackedStringArray(["", tr("Chạm biểu tượng trang: Đổi trang")]))
	entries.append(PackedStringArray(["", tr("Chạm ô: Chọn")]))
	return entries


func _key_footer_entries() -> Array[PackedStringArray]:
	var entries: Array[PackedStringArray] = []
	if _mode == Mode.TAB:
		entries.append(PackedStringArray([PageTabs.key_name(toggle_action), tr("Đóng")]))
		entries.append(PackedStringArray([
			"%s / %s" % [PageTabs.key_name(previous_page_action), PageTabs.key_name(next_page_action)], tr("Đổi trang")]))
		entries.append(PackedStringArray([PageTabs.key_name(&"ui_accept"), tr("Xác nhận")]))
		entries.append(PackedStringArray([PageTabs.key_name(&"ui_cancel"), tr("Quay lại")]))
	else:
		entries.append(PackedStringArray([
			"%s / %s" % [PageTabs.key_name(help_action), PageTabs.key_name(&"ui_cancel")], tr("Đóng")]))
		entries.append(PackedStringArray([PageTabs.key_name(&"ui_accept"), tr("Xác nhận")]))
	return entries


func _add_footer_entry() -> void:
	var group := HBoxContainer.new()
	group.mouse_filter = Control.MOUSE_FILTER_IGNORE
	group.add_theme_constant_override(&"separation", style.footer_key_gap)
	var key := KeyGlyph.new()
	key.mouse_filter = Control.MOUSE_FILTER_IGNORE
	key.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	key.font_size = style.key_font
	key.text_color = style.ink
	key.border_color = Color(style.dim, 0.7)
	key.fill_color = Color(0.0, 0.0, 0.0, 0.45)
	var label := Label.new()
	label.add_theme_font_size_override(&"font_size", style.key_font)
	label.add_theme_color_override(&"font_color", style.dim)
	group.add_child(key)
	group.add_child(label)
	group.gui_input.connect(_on_footer_input.bind(_footer_keys.size()))
	if _footer_keys.is_empty():
		group.draw.connect(_draw_close.bind(group))
	_footer.add_child(group)
	_footer_keys.append(key)
	_footer_labels.append(label)


func _draw_close(group: Control) -> void:
	if TouchControls.is_touch_mode():
		group.draw_texture_rect(style.skin.swipe, Rect2(Vector2.ZERO, group.size), false)


## Chỉ mục nút Đóng (index 0) nhận chạm, và chỉ khi chơi cảm ứng (mouse_filter đặt ở _refresh_footer)
func _on_footer_input(event: InputEvent, index: int) -> void:
	var click := event as InputEventMouseButton
	if index == 0 and click and click.pressed and click.button_index == MOUSE_BUTTON_LEFT:
		accept_event()
		close()


func _play_sound(kind: StringName) -> void:
	var stream: AudioStream = style.get(&"sound_%s" % kind) if style else null
	if stream == null and style != null and (kind == &"charm_equip" or kind == &"charm_unequip"):
		stream = style.sound_confirm
	if stream:
		_sound.stream = stream
		if kind == &"move":
			_sound.pitch_scale = randf_range(0.94, 1.06)
		elif kind == &"page":
			_sound.pitch_scale = randf_range(0.95, 1.05)
		elif kind in [&"confirm", &"charm_equip", &"charm_unequip"]:
			_sound.pitch_scale = randf_range(0.96, 1.04)
		else:
			_sound.pitch_scale = 1.0
		_sound.play()
