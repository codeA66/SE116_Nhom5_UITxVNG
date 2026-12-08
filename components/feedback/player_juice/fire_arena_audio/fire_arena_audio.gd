class_name FireArenaAudio
extends Node3D
## Thành phần âm thanh môi trường dùng chung cho đấu trường Lửa (Voi, Hổ, Pyralon & Boss Lab).
## Quản lý nền núi lửa, thác dung nham (tùy chọn), tiếng bùng chậu lửa và đóng/mở cổng sắt trên bus SFX.
## Không dùng _process; chuyển nhiệt dùng Tween và tự dọn sạch khi rời scene.

const SILENT_DB: float = -48.0

@export var bus: StringName = &"SFX"
@export var include_lava_cascade: bool = false
@export var initial_heat: float = 0.25

@export_group("Streams")
@export var volcano_stream: AudioStream = preload("res://assets/audio/ambience/fire_arena/volcano_ambience.ogg")
@export var cascade_stream: AudioStream = preload("res://assets/audio/ambience/fire_arena/lava_waterfall.ogg")
@export var brazier_stream: AudioStream = preload("res://assets/audio/ambience/fire_arena/fire_brazier_ignite.ogg")
@export var gate_slam_stream: AudioStream = preload("res://assets/audio/ambience/fire_arena/fire_arena_gate_slam.ogg")
@export var portcullis_open_stream: AudioStream = preload("res://assets/audio/ambience/fire_arena/fire_arena_portcullis_open.ogg")
@export var extra_loop_stream: AudioStream = null

@export_group("Volumes (dB)")
@export_range(-40.0, 0.0, 0.5) var cool_volcano_db: float = -24.0
@export_range(-40.0, 0.0, 0.5) var base_volcano_db: float = -16.5
@export_range(-40.0, 0.0, 0.5) var hot_volcano_db: float = -11.5
@export_range(-40.0, 0.0, 0.5) var cool_cascade_db: float = -27.0
@export_range(-40.0, 0.0, 0.5) var base_cascade_db: float = -17.5
@export_range(-40.0, 0.0, 0.5) var hot_cascade_db: float = -12.0
@export_range(-40.0, 0.0, 0.5) var cool_extra_db: float = -26.0
@export_range(-40.0, 0.0, 0.5) var base_extra_db: float = -16.0
@export_range(-40.0, 0.0, 0.5) var hot_extra_db: float = -11.0
@export_range(-24.0, 12.0, 0.5) var brazier_db: float = -5.5
@export_range(-24.0, 12.0, 0.5) var gate_slam_db: float = 0.5
@export_range(-24.0, 12.0, 0.5) var portcullis_open_db: float = -1.5

@export_group("3D Pool")
@export_range(1, 10) var fx_voices: int = 5
@export_range(4.0, 60.0, 1.0) var unit_size: float = 26.0
@export_range(0.0, 140.0, 1.0) var max_distance: float = 85.0

var _volcano_player: AudioStreamPlayer
var _cascade_player: AudioStreamPlayer
var _extra_player: AudioStreamPlayer
var _fx_players: Array[AudioStreamPlayer3D] = []
var _next_fx_voice: int = 0
var _last_brazier_ms: int = -1000000
var _heat_tween: Tween
var _heat: float = 0.25


func _ready() -> void:
	set_process(false)
	set_physics_process(false)
	_volcano_player = _make_loop_player(&"VolcanoAmbience", volcano_stream)
	_cascade_player = _make_loop_player(&"LavaCascadeAmbience", cascade_stream if include_lava_cascade else null)
	if extra_loop_stream != null:
		_extra_player = _make_loop_player(&"ExtraArenaAmbience", extra_loop_stream)
	for i: int in fx_voices:
		var p := AudioStreamPlayer3D.new()
		p.name = &"FireArenaFx_%d" % i
		p.bus = bus
		p.unit_size = unit_size
		p.max_distance = max_distance
		p.attenuation_filter_cutoff_hz = 20500.0
		p.attenuation_filter_db = 0.0
		p.panning_strength = 0.65
		add_child(p)
		_fx_players.append(p)
	_heat = clampf(initial_heat, -1.0, 1.0)
	_apply_heat(_heat)
	_start_loops()


func _exit_tree() -> void:
	if _heat_tween != null:
		_heat_tween.kill()
		_heat_tween = null
	if _volcano_player != null:
		_volcano_player.stop()
	if _cascade_player != null:
		_cascade_player.stop()
	if _extra_player != null:
		_extra_player.stop()
	for p: AudioStreamPlayer3D in _fx_players:
		if p != null and p.playing:
			p.stop()


## Điều chỉnh cường độ nhiệt môi trường (-1.0: nguội hẳn, 0.0: ấm nhẹ, 1.0: sục sôi Phase 2).
func set_heat_level(heat: float, duration: float = 0.8) -> void:
	var target := clampf(heat, -1.0, 1.0)
	if _heat_tween != null:
		_heat_tween.kill()
		_heat_tween = null
	if duration <= 0.02 or not is_inside_tree():
		_apply_heat(target)
		return
	var tw := create_tween().set_ignore_time_scale()
	tw.tween_method(_apply_heat, _heat, target, duration)
	_heat_tween = tw


func get_heat_level() -> float:
	return _heat


func play_brazier_ignite(world_pos: Vector3, min_interval: float = 0.08) -> bool:
	var now_ms := Time.get_ticks_msec()
	if min_interval > 0.0 and float(now_ms - _last_brazier_ms) < min_interval * 1000.0:
		return false
	_last_brazier_ms = now_ms
	return play_one_shot_at(brazier_stream, world_pos, brazier_db, randf_range(0.94, 1.06))


func play_gate_slam(world_pos: Vector3 = Vector3.ZERO) -> bool:
	return play_one_shot_at(gate_slam_stream, world_pos, gate_slam_db, randf_range(0.97, 1.03))


func play_portcullis_open(world_pos: Vector3 = Vector3.ZERO) -> bool:
	return play_one_shot_at(portcullis_open_stream, world_pos, portcullis_open_db, randf_range(0.98, 1.02))


func play_one_shot_at(stream: AudioStream, world_pos: Vector3, volume_db: float = 0.0, pitch_scale: float = 1.0) -> bool:
	if stream == null or _fx_players.is_empty():
		return false
	var idx := _pick_fx_voice()
	var p := _fx_players[idx]
	if is_inside_tree() and world_pos != Vector3.ZERO:
		p.global_position = world_pos
	else:
		p.position = Vector3.ZERO
	p.stream = stream
	p.volume_db = volume_db
	p.pitch_scale = maxf(0.25, pitch_scale)
	p.play()
	return true


## Tự động nối tiếng sập/mở với node ArenaGate để không phải lặp lại code ở mỗi phòng.
func bind_gate(gate: Node) -> void:
	if gate == null:
		return
	var gate_pos: Vector3 = gate.global_position if gate is Node3D else Vector3.ZERO
	if gate.has_signal(&"closed"):
		var cb_close := play_gate_slam.bind(gate_pos)
		if not gate.is_connected(&"closed", cb_close):
			gate.connect(&"closed", cb_close)
	if gate.has_signal(&"opened"):
		var cb_open := play_portcullis_open.bind(gate_pos)
		if not gate.is_connected(&"opened", cb_open):
			gate.connect(&"opened", cb_open)


func _make_loop_player(node_name: StringName, stream: AudioStream) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.name = node_name
	p.bus = bus
	p.stream = stream
	p.volume_db = SILENT_DB
	add_child(p)
	return p


func _start_loops() -> void:
	if _volcano_player != null and _volcano_player.stream != null and not _volcano_player.playing:
		_volcano_player.play()
	if include_lava_cascade and _cascade_player != null and _cascade_player.stream != null and not _cascade_player.playing:
		_cascade_player.play()
	if _extra_player != null and _extra_player.stream != null and not _extra_player.playing:
		_extra_player.play()


func _apply_heat(heat: float) -> void:
	_heat = clampf(heat, -1.0, 1.0)
	if _volcano_player != null:
		var v_db := lerpf(cool_volcano_db, base_volcano_db, _heat + 1.0) if _heat < 0.0 else lerpf(base_volcano_db, hot_volcano_db, _heat)
		_volcano_player.volume_db = v_db
	if _cascade_player != null and include_lava_cascade:
		var c_db := lerpf(cool_cascade_db, base_cascade_db, _heat + 1.0) if _heat < 0.0 else lerpf(base_cascade_db, hot_cascade_db, _heat)
		_cascade_player.volume_db = c_db
	if _extra_player != null:
		var e_db := lerpf(cool_extra_db, base_extra_db, _heat + 1.0) if _heat < 0.0 else lerpf(base_extra_db, hot_extra_db, _heat)
		_extra_player.volume_db = e_db


func _pick_fx_voice() -> int:
	for offset: int in _fx_players.size():
		var idx := (_next_fx_voice + offset) % _fx_players.size()
		if not _fx_players[idx].playing:
			_next_fx_voice = (idx + 1) % _fx_players.size()
			return idx
	var fallback := _next_fx_voice
	_next_fx_voice = (_next_fx_voice + 1) % _fx_players.size()
	return fallback
