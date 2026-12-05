class_name RewardAcquireScreen
extends CanvasLayer
## Màn nhận nâng cấp (máu, ô bùa...) cùng phong cách màn nhận kỹ năng: tối dần, vòng sáng nở, bảng các dòng thưởng,
## bấm OK thì icon bay về HUD rồi game chạy tiếp. Dừng game trong lúc hiện.
## Người gọi (NPC, rương...) lấy màn qua group PRESENTER_GROUP rồi await present(): không cần biết đường dẫn HUD.

signal presented(reward: RewardData)
signal closed(reward: RewardData)
## Nút OK và phím xác nhận cùng phát tín hiệu này để present() chỉ chờ một chỗ
signal _confirm_requested

const PRESENTER_GROUP: StringName = &"reward_presenter"

@export var confirm_actions: Array[StringName] = [&"ui_accept", &"interact"]
@export_range(0.0, 1.0, 0.01) var black_alpha: float = 0.88
@export_range(0.05, 2.0, 0.05) var black_in_time: float = 0.4
@export_range(0.05, 3.0, 0.05) var burst_time: float = 0.8
@export_range(0.05, 2.0, 0.05) var panel_in_time: float = 0.35
## Thời gian giữa các dòng thưởng hiện lần lượt
@export_range(0.0, 1.0, 0.05) var row_stagger: float = 0.18
@export_range(0.05, 2.0, 0.05) var fly_time: float = 0.55
@export_range(0.05, 2.0, 0.05) var black_out_time: float = 0.35
@export var row_icon_size: float = 64.0
@export var row_font_size: int = 32

var _busy: bool = false
var _confirmed: bool = false
var _paused_by_me: bool = false
var _mouse_mode: Input.MouseMode = Input.MOUSE_MODE_VISIBLE
var _rows: Array[HBoxContainer] = []
var _fly_icons: Array[TextureRect] = []

@onready var _root: Control = $Root
@onready var _black: ColorRect = $Root/Black
@onready var _burst: ColorRect = $Root/Burst
@onready var _burst_material: ShaderMaterial = _burst.material as ShaderMaterial
@onready var _panel: Control = $Root/Center/Panel
@onready var _title: Label = %Title
@onready var _row_list: VBoxContainer = %Rows
@onready var _ok: Button = %Ok


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_to_group(PRESENTER_GROUP)
	hide()
	set_process_unhandled_input(false)
	_ok.pressed.connect(_confirm)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_echo():
		return
	for action: StringName in confirm_actions:
		if event.is_action_pressed(action):
			get_viewport().set_input_as_handled()
			_confirm()
			return


func is_busy() -> bool:
	return _busy


## Diễn trọn màn cho một phần thưởng; trả về khi người chơi đã bấm OK và game chạy lại
func present(reward: RewardData) -> void:
	if reward == null or _busy:
		return
	_busy = true
	_confirmed = false
	_pause_game()
	_fill(reward)
	_black.color.a = 0.0
	_panel.modulate.a = 0.0
	_burst_material.set_shader_parameter(&"accent", reward.accent_color)
	_burst_material.set_shader_parameter(&"progress", 0.0)
	_burst.show()
	show()
	presented.emit(reward)
	await create_tween().tween_property(_black, ^"color:a", black_alpha, black_in_time).finished
	var burst := create_tween()
	burst.tween_property(_burst_material, ^"shader_parameter/progress", 1.0, burst_time) \
		.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	burst.tween_callback(_burst.hide)
	await _show_panel(reward)
	_ok.grab_focus()
	set_process_unhandled_input(true)
	if not _confirmed:
		await _confirm_requested
	set_process_unhandled_input(false)
	_ok.release_focus()
	await _fly_to_hud(reward)
	var out := create_tween().set_parallel()
	out.tween_property(_panel, ^"modulate:a", 0.0, black_out_time)
	out.tween_property(_black, ^"color:a", 0.0, black_out_time)
	await out.finished
	hide()
	# Chờ một frame: phím vừa bấm để đóng (F / Space) không lọt sang player
	await get_tree().process_frame
	_resume_game()
	_busy = false
	closed.emit(reward)


func _confirm() -> void:
	if _confirmed or not _busy:
		return
	_confirmed = true
	_confirm_requested.emit()


func _fill(reward: RewardData) -> void:
	_title.text = reward.title
	_title.add_theme_color_override(&"font_color", reward.accent_color)
	# Dùng lại hàng cũ, chỉ tạo thêm khi phần thưởng có nhiều dòng hơn lần trước
	while _rows.size() < reward.entries.size():
		_rows.append(_make_row())
	for index in _rows.size():
		var row := _rows[index]
		row.visible = index < reward.entries.size()
		if not row.visible:
			continue
		var entry := reward.entries[index]
		(row.get_child(0) as TextureRect).texture = entry.icon
		(row.get_child(1) as Label).text = entry.title
		row.modulate.a = 0.0


func _make_row() -> HBoxContainer:
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override(&"separation", 18)
	var icon := TextureRect.new()
	icon.custom_minimum_size = Vector2.ONE * row_icon_size
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	row.add_child(icon)
	var label := Label.new()
	label.add_theme_font_size_override(&"font_size", row_font_size)
	label.add_theme_color_override(&"font_color", Color(0.968627, 0.913725, 0.803922))
	row.add_child(label)
	_row_list.add_child(row)
	return row


func _show_panel(reward: RewardData) -> void:
	var tween := create_tween()
	tween.tween_property(_panel, ^"modulate:a", 1.0, panel_in_time)
	for index in reward.entries.size():
		tween.tween_property(_rows[index], ^"modulate:a", 1.0, panel_in_time).set_delay(row_stagger if index > 0 else 0.0)
	await tween.finished


## Icon của dòng có hud_target_group bay về ô HUD tương ứng; không có đích thì bỏ qua
func _fly_to_hud(reward: RewardData) -> void:
	var tween: Tween = null
	for index in reward.entries.size():
		var entry := reward.entries[index]
		if entry.hud_target_group.is_empty():
			continue
		var target := get_tree().get_first_node_in_group(entry.hud_target_group) as Control
		if target == null or not target.is_visible_in_tree():
			continue
		var source := _rows[index].get_child(0) as TextureRect
		var fly := _fly_icon(index)
		fly.texture = entry.icon
		fly.size = source.size
		fly.global_position = source.global_position
		fly.modulate.a = 1.0
		fly.show()
		var end := target.get_global_rect().get_center() - fly.size * 0.25
		if tween == null:
			tween = create_tween().set_parallel()
		tween.tween_property(fly, ^"global_position", end, fly_time).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
		tween.tween_property(fly, ^"scale", Vector2.ONE * 0.5, fly_time)
		tween.tween_property(fly, ^"modulate:a", 0.0, fly_time * 0.4).set_delay(fly_time * 0.6)
	if tween == null:
		return
	await tween.finished
	for fly in _fly_icons:
		fly.hide()
		fly.scale = Vector2.ONE


func _fly_icon(index: int) -> TextureRect:
	while _fly_icons.size() <= index:
		var fly := TextureRect.new()
		fly.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		fly.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		fly.mouse_filter = Control.MOUSE_FILTER_IGNORE
		fly.hide()
		_root.add_child(fly)
		_fly_icons.append(fly)
	return _fly_icons[index]


func _pause_game() -> void:
	if get_tree().paused:
		return
	get_tree().paused = true
	_paused_by_me = true
	_mouse_mode = Input.mouse_mode
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _resume_game() -> void:
	# Chỉ bỏ dừng khi chính màn này dừng game
	if not _paused_by_me:
		return
	_paused_by_me = false
	Input.mouse_mode = _mouse_mode
	get_tree().paused = false
