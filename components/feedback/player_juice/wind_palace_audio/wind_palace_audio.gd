class_name WindPalaceAudio
extends Node3D
## Âm thanh môi trường riêng cho Đền Gió (gió tầng cao + chuông gió/bùa ofuda).
## Không dùng _process; bật/tắt bằng auto_start hoặc signal vào/ra trigger_area và fade mượt qua Tween.

const SILENT_DB: float = -48.0

@export_group("Audio Streams")
@export var sky_wind_stream: AudioStream = preload("res://assets/audio/ambience/wind_palace/wind_palace_sky_ambience.ogg")
@export var chimes_stream: AudioStream = preload("res://assets/audio/ambience/wind_palace/wind_palace_chimes_ofuda.ogg")
@export var bus: StringName = &"SFX"

@export_group("Mix")
@export_range(-40.0, 6.0, 0.5) var sky_wind_db: float = -15.0
@export_range(-40.0, 6.0, 0.5) var chimes_db: float = -18.5
@export_range(0.0, 5.0, 0.1) var fade_duration: float = 1.2

@export_group("Activation")
@export var auto_start: bool = true
@export var trigger_area: Area3D

var _wind_player: AudioStreamPlayer
var _chimes_player: AudioStreamPlayer
var _fade_tween: Tween
var _active: bool = false


func _ready() -> void:
	_wind_player = _make_player(&"SkyWindPlayer", sky_wind_stream)
	_chimes_player = _make_player(&"ChimesOfudaPlayer", chimes_stream)
	if trigger_area != null:
		trigger_area.body_entered.connect(_on_trigger_body_entered)
		trigger_area.body_exited.connect(_on_trigger_body_exited)
	if auto_start:
		set_active(true, 0.0)
	elif trigger_area != null:
		call_deferred(&"_sync_initial_overlap")


func _exit_tree() -> void:
	stop_all()


## Bật hoặc tắt lớp nền Đền Gió với thời gian fade tùy chỉnh (0.0 để cắt tức thì).
func set_active(active: bool, fade_override: float = -1.0) -> void:
	_active = active
	if _wind_player == null or _chimes_player == null:
		return
	_kill_tween()
	var fade_sec := maxf(fade_override if fade_override >= 0.0 else fade_duration, 0.0)
	if active:
		_ensure_playing(_wind_player, sky_wind_stream)
		_ensure_playing(_chimes_player, chimes_stream)
		if fade_sec <= 0.02 or not is_inside_tree():
			_wind_player.volume_db = sky_wind_db
			_chimes_player.volume_db = chimes_db
			return
		_fade_tween = create_tween().set_parallel(true)
		_fade_tween.tween_property(_wind_player, ^"volume_db", sky_wind_db, fade_sec)
		_fade_tween.tween_property(_chimes_player, ^"volume_db", chimes_db, fade_sec)
		return

	if fade_sec <= 0.02 or not is_inside_tree():
		_stop_players()
		return
	_fade_tween = create_tween().set_parallel(true)
	_fade_tween.tween_property(_wind_player, ^"volume_db", SILENT_DB, fade_sec)
	_fade_tween.tween_property(_chimes_player, ^"volume_db", SILENT_DB, fade_sec)
	_fade_tween.chain().tween_callback(_stop_players)


func is_ambience_active() -> bool:
	return _active


func stop_all() -> void:
	_active = false
	_kill_tween()
	_stop_players()


func _make_player(node_name: StringName, stream: AudioStream) -> AudioStreamPlayer:
	var player := AudioStreamPlayer.new()
	player.name = node_name
	player.bus = bus
	player.stream = stream
	player.volume_db = SILENT_DB
	add_child(player)
	return player


func _ensure_playing(player: AudioStreamPlayer, stream: AudioStream) -> void:
	if stream == null:
		return
	if player.stream != stream:
		player.stream = stream
	if not player.playing:
		player.volume_db = SILENT_DB
		player.play()


func _stop_players() -> void:
	if _wind_player != null:
		_wind_player.stop()
	if _chimes_player != null:
		_chimes_player.stop()


func _kill_tween() -> void:
	if _fade_tween != null:
		_fade_tween.kill()
		_fade_tween = null


func _sync_initial_overlap() -> void:
	if trigger_area == null or not is_inside_tree():
		return
	for body: Node3D in trigger_area.get_overlapping_bodies():
		if body.is_in_group(&"player"):
			set_active(true, 0.25)
			return


func _on_trigger_body_entered(body: Node3D) -> void:
	if body.is_in_group(&"player"):
		set_active(true)


func _on_trigger_body_exited(body: Node3D) -> void:
	if trigger_area == null or not body.is_in_group(&"player"):
		return
	for remaining: Node3D in trigger_area.get_overlapping_bodies():
		if remaining != body and remaining.is_in_group(&"player"):
			return
	set_active(false)
