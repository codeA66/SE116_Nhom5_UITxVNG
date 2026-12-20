class_name SlowMoDashPrompt
extends CanvasLayer
## Lần đầu bẫy / quái sắp đánh: thời gian gần như dừng, tối viền, hiện "[phím] Lướt né!" giữa màn; người chơi bấm
## lướt thì thời gian chạy lại và Foxy lướt ra. Nguồn kích hoạt: một signal bất kỳ (vd. LaserStatue.locked) và / hoặc
## quái trong danh sách vào attack_state. Dùng HitStop.begin_cinematic để không đè hitstop của đòn đánh.

signal opened
signal closed

## Nguồn báo sắp đánh; vị trí của nó là hướng đòn tới (để trống nếu chỉ dùng enemies)
@export var trigger_source: Node3D
@export var trigger_signal: StringName = &"locked"
## Quái: vào attack_state lần đầu thì kích hoạt
@export var enemies: Array[Enemy] = []
## Chỉ kích hoạt khi người chơi đứng trong vùng này (để trống = mọi nơi)
@export var zone_area: Area3D
## Số lần chậm; sau đó người chơi tự né ở tốc độ thường
@export var times: int = 1
@export var time_scale: float = 0.05
@export var action: StringName = &"dash"
@export var prompt_text: String = "Lướt né!"
## Dòng nhỏ dưới chữ chính, giải thích vì sao lướt (vd. đang lướt thì không nhận sát thương). Để trống = ẩn
@export var sub_text: String = ""
## Chữ thay cho phím khi chơi cảm ứng mà bố cục cảm ứng không có nút của action (bình thường vẽ biểu tượng nút)
@export var touch_key_text: String = "Nút Lướt"
## Bài ghi vào sổ hướng dẫn khi cảnh chậm mở (không bật popup nhỏ vì chữ giữa màn đã đủ)
@export var tutorial: TutorialData
@export_group("Xoay ngang")
## Bật: xoay Foxy ngang với hướng đòn tới, để chỉ cần bấm lướt là né được
@export var turn_sideways: bool = true
## Tầm dò tường hai bên để chọn phía trống
@export var side_probe_distance: float = 3.0
@export_flags_3d_physics var wall_mask: int = 1
@export_group("Hiện")
@export var fade_time: float = 0.12
## Giây vệt bút lông nền quét hết bề ngang (thời gian thật, không bị chậm theo cảnh chậm)
@export_range(0.05, 2.0, 0.01) var sweep_time: float = 0.22
@export_group("Cảm ứng")
## Cạnh biểu tượng nút (px); ô tròn bao quanh lớn hơn theo lề
@export var touch_icon_size: float = 64.0
@export var touch_icon_padding: float = 14.0
## Nền tối như nút trên màn để biểu tượng sáng màu nổi lên (ô phím bàn phím màu ngà sẽ làm chìm biểu tượng)
@export var touch_fill_color: Color = Color(0.13, 0.12, 0.11, 0.95)
@export var touch_ring_color: Color = Color(0.86, 0.74, 0.48, 1.0)
@export var touch_ring_width: int = 3
@export_group("Âm thanh")
@export var sound_open: AudioStream = preload("res://assets/audio/sfx/system/ui_core/ui_tab_switch.ogg")
@export var sound_open_volume_db: float = -3.0
@export var sound_open_pitch: float = 0.88

var _player: Player
var _shown: int = 0
var _open: bool = false
var _player_inside: bool = false
## Đã thấy phím lướt được thả kể từ lúc mở: đang giữ sẵn từ trước thì phải thả rồi bấm lại
var _armed: bool = false
var _key_style: StyleBox
var _touch_style: StyleBoxFlat
var _touch_icon: TextureRect
var _sfx: AudioStreamPlayer

@onready var _root: Control = $Root
@onready var _key: Label = %Key
@onready var _text: Label = %Text
@onready var _sub: Label = %Sub
@onready var _stroke: InkStroke = %Stroke
@onready var _key_box: PanelContainer = _key.get_parent() as PanelContainer


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	hide()
	set_process(false)
	_sfx = AudioStreamPlayer.new()
	_sfx.name = "UiSfx"
	_sfx.bus = &"SFX"
	_sfx.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_sfx)
	_text.text = prompt_text
	_sub.text = sub_text
	_sub.visible = not sub_text.is_empty()
	_setup_touch_key()
	var zone := _find_zone()
	if zone:
		zone.player_spawned.connect(func(player: Player) -> void: _player = player)
	if trigger_source != null and trigger_source.has_signal(trigger_signal):
		var handler := _trigger.bind(trigger_source)
		var argc := _signal_arg_count(trigger_source, trigger_signal)
		if argc > 0:
			handler = handler.unbind(argc)
		trigger_source.connect(trigger_signal, handler)
	for enemy: Enemy in enemies:
		if enemy:
			enemy.state_machine.state_changed.connect(_on_enemy_state_changed.bind(enemy))
	if zone_area:
		zone_area.body_entered.connect(_on_zone_body.bind(true))
		zone_area.body_exited.connect(_on_zone_body.bind(false))


func is_open() -> bool:
	return _open


func _process(_delta: float) -> void:
	# Chỉ chạy khi đang mở. Đọc trạng thái giữ (không dùng just_pressed: lệch khung với bấm cảm ứng / giả lập)
	if not Input.is_action_pressed(action):
		_armed = true
	elif _armed:
		_close()


func _trigger(threat: Node3D) -> void:
	if _open or _shown >= times or not is_instance_valid(_player) or not _player.controls_enabled:
		return
	if zone_area != null and not _player_inside:
		return
	if _player.state_machine.current_state.name == PlayerState.DASH:
		return
	_shown += 1
	_open = true
	_armed = not Input.is_action_pressed(action)
	if turn_sideways and is_instance_valid(threat):
		_face_sideways(threat.global_position)
	HitStop.begin_cinematic(self, time_scale)
	_apply_key_mode()
	_root.modulate.a = 0.0
	_stroke.head = 0.0
	show()
	_play_open_sfx()
	var tween := create_tween().set_ignore_time_scale().set_parallel()
	tween.tween_property(_root, ^"modulate:a", 1.0, fade_time)
	tween.tween_property(_stroke, ^"head", 1.0, sweep_time).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	set_process(true)
	if tutorial:
		GameState.unlock_tutorial(tutorial, false)
	opened.emit()


func _close() -> void:
	if not _open:
		return
	_open = false
	set_process(false)
	HitStop.end_cinematic(self)
	hide()
	closed.emit()


func _setup_touch_key() -> void:
	_key_style = _key_box.get_theme_stylebox(&"panel")
	_touch_style = StyleBoxFlat.new()
	_touch_style.bg_color = touch_fill_color
	_touch_style.border_color = touch_ring_color
	_touch_style.set_border_width_all(maxi(touch_ring_width, 0))
	_touch_style.set_corner_radius_all(512)
	_touch_style.set_content_margin_all(maxf(touch_icon_padding, 0.0))
	_touch_style.anti_aliasing = true
	_touch_icon = TextureRect.new()
	_touch_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_touch_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_touch_icon.custom_minimum_size = Vector2.ONE * maxf(touch_icon_size, 1.0)
	_touch_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_touch_icon.hide()
	_key_box.add_child(_touch_icon)


## Cảm ứng: ô tròn có biểu tượng nút; bố cục thiếu nút thì chữ touch_key_text; bàn phím: tên phím
func _apply_key_mode() -> void:
	var touch := TouchControls.is_touch_mode()
	var icon: Texture2D = _touch_button_icon() if touch else null
	_touch_icon.texture = icon
	_touch_icon.visible = icon != null
	_key.visible = icon == null
	_key.text = touch_key_text if touch else TutorialData.get_action_key_name(action)
	_key_box.add_theme_stylebox_override(&"panel", _touch_style if icon != null else _key_style)


func _touch_button_icon() -> Texture2D:
	var layout: TouchLayoutData = TouchControls.get_layout()
	var button: TouchButtonData = layout.find_button(action) if layout != null else null
	return button.icon if button != null else null


func _face_sideways(threat_position: Vector3) -> void:
	var away := _player.global_position - threat_position
	away.y = 0.0
	if away.length_squared() < 0.0001:
		return
	var side := Vector3(-away.z, 0.0, away.x).normalized()
	if not _is_clear(side) and _is_clear(-side):
		side = -side
	_player.face_instantly(side)


func _is_clear(direction: Vector3) -> bool:
	var from := _player.global_position + Vector3.UP * 0.6
	var query := PhysicsRayQueryParameters3D.create(from, from + direction * side_probe_distance, wall_mask)
	return _player.get_world_3d().direct_space_state.intersect_ray(query).is_empty()


func _on_enemy_state_changed(_from: StringName, to: StringName, enemy: Enemy) -> void:
	if to == enemy.attack_state:
		_trigger(enemy)


func _on_zone_body(body: Node3D, inside: bool) -> void:
	if body is Player:
		_player_inside = inside


func _find_zone() -> ZoneRoot:
	var node := get_parent()
	while node != null and not node is ZoneRoot:
		node = node.get_parent()
	return node as ZoneRoot


func _signal_arg_count(source: Object, signal_name: StringName) -> int:
	for info: Dictionary in source.get_signal_list():
		if info["name"] == signal_name:
			return (info["args"] as Array).size()
	return 0


func _play_open_sfx() -> void:
	if _sfx == null or sound_open == null:
		return
	_sfx.stream = sound_open
	_sfx.volume_db = sound_open_volume_db
	_sfx.pitch_scale = sound_open_pitch
	_sfx.play()
