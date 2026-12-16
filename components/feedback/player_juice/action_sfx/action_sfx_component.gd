class_name ActionSfxComponent
extends Node3D
## Phát âm thanh cho hành động của nhân vật theo sự kiện, âm thanh lấy từ ActionSfxSet.
## Nguồn sự kiện đều là signal (không kiểm tra mỗi frame):
##  - hitbox.activated -> "swing", hitbox.hit_applied -> "hit"
##  - state_machine.state_changed -> tên sự kiện theo state_events (Dash -> "roll", Dead -> "death"...)
##  - health.damaged -> "hurt" khi nhân vật mất máu do sát thương
##  - hệ thống khác gọi play_footstep(), play_land() hoặc play() với tên sự kiện
## Dùng vài AudioStreamPlayer3D tạo sẵn, phát xoay vòng, không tạo node mới mỗi lần.

@export var sfx: ActionSfxSet
@export var hitbox: HitboxComponent
@export var state_machine: StateMachine
## State -> sự kiện phát khi vừa vào state
@export var state_events: Dictionary[StringName, StringName] = {}
@export var swing_event: StringName = &"swing"
@export var hit_event: StringName = &"hit"
@export var land_event: StringName = &"land"
## Số tiếng phát chồng cùng lúc tối đa
@export_range(1, 16) var voices: int = 4
@export var bus: StringName = &"SFX"

@export_group("3D Audio")
## Khoảng cách tham chiếu suy hao âm lượng (tăng lên ~24-32 cho boss camera nhìn xa từ trên xuống)
@export_range(1.0, 80.0, 0.5) var unit_size: float = 10.0
## 0.0 = không giới hạn khoảng cách nghe tối đa (mặc định của Godot)
@export_range(0.0, 200.0, 1.0) var max_distance: float = 0.0
## Tần số lọc suy hao theo khoảng cách (đặt 20500Hz để không bị nghẹt dải cao khi camera xa)
@export_range(500.0, 20500.0, 100.0) var attenuation_filter_cutoff_hz: float = 5000.0
@export_range(-24.0, 0.0, 0.5) var attenuation_filter_db: float = -24.0
@export_range(0.0, 2.0, 0.05) var panning_strength: float = 1.0

var _players: Array[AudioStreamPlayer3D] = []
var _voice_events: Array[StringName] = []
var _last_play_msec: Dictionary[StringName, int] = {}
var _next_voice: int = 0


func _ready() -> void:
	for index: int in voices:
		var player := AudioStreamPlayer3D.new()
		player.bus = bus
		player.unit_size = unit_size
		player.max_distance = max_distance
		player.attenuation_filter_cutoff_hz = attenuation_filter_cutoff_hz
		player.attenuation_filter_db = attenuation_filter_db
		player.panning_strength = panning_strength
		add_child(player)
		_players.append(player)
		_voice_events.append(&"")
	if hitbox != null:
		hitbox.activated.connect(_on_hitbox_activated)
		hitbox.hit_applied.connect(_on_hit_applied)
	if state_machine != null and not state_events.is_empty():
		state_machine.state_changed.connect(_on_state_changed)


## Phát âm thanh của sự kiện tại vị trí chủ thể; hỗ trợ tinh chỉnh âm lượng/cao độ, chống phát quá dày (min_interval) và bật/tắt lệch cao độ ngẫu nhiên.
func play(event: StringName, volume_offset_db: float = 0.0, pitch_offset: float = 0.0, min_interval: float = 0.0, randomize_pitch: bool = true) -> bool:
	return _play_internal(event, false, Vector3.ZERO, volume_offset_db, pitch_offset, min_interval, randomize_pitch)


## Phát âm thanh của sự kiện tại một tọa độ 3D cụ thể trên đấu trường (nổ tường, orb rơi, cột gió...).
func play_at(event: StringName, world_pos: Vector3, volume_offset_db: float = 0.0, pitch_offset: float = 0.0, min_interval: float = 0.0, randomize_pitch: bool = true) -> bool:
	return _play_internal(event, true, world_pos, volume_offset_db, pitch_offset, min_interval, randomize_pitch)


## Dừng ngay mọi voice đang phát đúng sự kiện (dùng khi đòn lướt bị ngắt bởi va tường hoặc đổi pha)
func stop(event: StringName) -> void:
	for i: int in _players.size():
		if _voice_events[i] == event and _players[i].playing:
			_players[i].stop()
			_voice_events[i] = &""


## Dừng toàn bộ âm thanh đang phát trên component (khi reset trận, hủy preview, hoặc chết)
func stop_all() -> void:
	for i: int in _players.size():
		if _players[i].playing:
			_players[i].stop()
		_voice_events[i] = &""


## Kiểm tra xem một sự kiện âm thanh có đang phát hay không
func is_playing_event(event: StringName) -> bool:
	for i: int in _players.size():
		if _voice_events[i] == event and _players[i].playing:
			return true
	return false


func play_melee_combo_swing(element_id: StringName, combo_index: int) -> void:
	if sfx == null or not sfx.melee_swing_events.has(element_id):
		return
	var events: PackedStringArray = sfx.melee_swing_events[element_id]
	if combo_index >= 0 and combo_index < events.size():
		play(StringName(events[combo_index]), 0.0, 0.0, 0.0, true)


func play_footstep() -> void:
	play(&"footstep", 0.0, 0.0, 0.0, true)


func play_hurt(_damage: int) -> void:
	play(&"hurt", 0.0, 0.0, 0.0, true)


## Hồi máu / năng lượng xong (Checkpoint)
func play_restored() -> void:
	play(&"heal_restore", 0.0, 0.0, 0.15, true)


## Nối thẳng với signal tiếp đất có kèm tốc độ (player: hard_landed)
func play_land(_impact_speed: float) -> void:
	play(land_event)


func _play_internal(
	event: StringName,
	use_world_pos: bool,
	world_pos: Vector3,
	volume_offset_db: float,
	pitch_offset: float,
	min_interval: float,
	randomize_pitch: bool = true
) -> bool:
	if sfx == null or _players.is_empty():
		return false
	var stream := sfx.get_stream(event)
	if stream == null:
		return false
	if min_interval > 0.0:
		var now_ms := Time.get_ticks_msec()
		var last_ms := int(_last_play_msec.get(event, -1000000))
		if float(now_ms - last_ms) < min_interval * 1000.0:
			return false
		_last_play_msec[event] = now_ms
	var voice_idx := _pick_voice_index()
	var player := _players[voice_idx]
	_voice_events[voice_idx] = event
	if use_world_pos and is_inside_tree():
		player.global_position = world_pos
	else:
		player.position = Vector3.ZERO
	player.stream = stream
	player.volume_db = sfx.get_volume_db(event) + volume_offset_db
	var jitter := randf_range(-sfx.pitch_variation, sfx.pitch_variation) if randomize_pitch else 0.0
	player.pitch_scale = maxf(0.25, 1.0 + pitch_offset + jitter)
	player.play()
	return true


func _pick_voice_index() -> int:
	# Ưu tiên voice đang rảnh để không cắt mất âm dài (gầm, chết) khi có tiếng mới chèn vào.
	for offset: int in _players.size():
		var idx := (_next_voice + offset) % _players.size()
		if not _players[idx].playing:
			_next_voice = (idx + 1) % _players.size()
			return idx
	var fallback := _next_voice
	_next_voice = (_next_voice + 1) % _players.size()
	return fallback


func _on_hitbox_activated(_attack: AttackData) -> void:
	play(swing_event)


func _on_hit_applied(_hurtbox: HurtboxComponent) -> void:
	play(hit_event)


func _on_state_changed(_from: StringName, to: StringName) -> void:
	var event: StringName = state_events.get(to, &"")
	if event != &"":
		play(event)
