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
## Chữ thay cho phím khi chơi cảm ứng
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

var _player: Player
var _shown: int = 0
var _open: bool = false
var _player_inside: bool = false
## Đã thấy phím lướt được thả kể từ lúc mở: đang giữ sẵn từ trước thì phải thả rồi bấm lại
var _armed: bool = false

@onready var _root: Control = $Root
@onready var _key: Label = %Key
@onready var _text: Label = %Text


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	hide()
	set_process(false)
	_text.text = prompt_text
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
	var touch := TouchControls.is_touch_mode()
	_key.text = touch_key_text if touch else TutorialData.get_action_key_name(action)
	_root.modulate.a = 0.0
	show()
	create_tween().set_ignore_time_scale().tween_property(_root, ^"modulate:a", 1.0, fade_time)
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
