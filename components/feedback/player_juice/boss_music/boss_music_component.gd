class_name BossMusicComponent
extends Node
## Quản lý nhạc nền boss dùng 2 AudioStreamPlayer trên bus Music để fade-in, crossfade mượt giữa các phase và fade-out khi boss chết.
## Không dùng _process; mọi chuyển âm đều chạy bằng Tween và tự dọn sạch ở _exit_tree().

const SILENT_DB: float = -46.0

@export var music_set: BossMusicSet
@export var bus: StringName = &"Music"

var _players: Array[AudioStreamPlayer] = []
var _tweens: Array[Tween] = [null, null]
var _active_slot: int = -1
var _current_phase: int = -1
var _fading_out: bool = false
var _zone_music_held: bool = false


func _ready() -> void:
	for i: int in 2:
		var p := AudioStreamPlayer.new()
		p.name = &"BossMusicSlot_%d" % i
		p.bus = bus
		p.volume_db = SILENT_DB
		add_child(p)
		_players.append(p)


func _exit_tree() -> void:
	stop_music(0.0)


func play_phase(phase_index: int, fade_override: float = -1.0) -> bool:
	if music_set == null or _players.size() < 2:
		return false
	var stream := music_set.get_phase_stream(phase_index)
	if stream == null:
		return false
	var was_playing := _active_slot >= 0 and _players[_active_slot].playing and not _fading_out
	var fade_sec := fade_override if fade_override >= 0.0 else (music_set.crossfade_sec if was_playing else music_set.fade_in_sec)
	_acquire_zone_music(fade_sec)
	if _current_phase == phase_index and _active_slot >= 0 and _players[_active_slot].playing and not _fading_out:
		return true

	var target_db := music_set.get_phase_volume_db(phase_index)
	var prev_slot := _active_slot
	var next_slot := 0 if _active_slot != 0 else 1

	_current_phase = phase_index
	_active_slot = next_slot
	_fading_out = false

	# Fade-out track cũ song song để crossfade không bị hẫng âm lượng.
	if prev_slot >= 0 and prev_slot != next_slot and _players[prev_slot].playing:
		_fade_slot_out(prev_slot, fade_sec)

	var incoming := _players[next_slot]
	_kill_slot_tween(next_slot)
	if incoming.stream != stream or not incoming.playing:
		incoming.stream = stream
		incoming.volume_db = SILENT_DB
		incoming.play()

	if fade_sec <= 0.02 or not is_inside_tree():
		incoming.volume_db = target_db
		return true

	var tw := create_tween()
	tw.tween_property(incoming, ^"volume_db", target_db, fade_sec)
	_tweens[next_slot] = tw
	return true


func stop_music(fade_override: float = -1.0) -> void:
	_current_phase = -1
	_active_slot = -1
	var fade_sec := fade_override if fade_override >= 0.0 else (music_set.fade_out_sec if music_set != null else 1.5)
	_release_zone_music(fade_sec)
	if fade_sec <= 0.02 or not is_inside_tree():
		_fading_out = false
		for i: int in _players.size():
			_kill_slot_tween(i)
			_players[i].stop()
		return
	_fading_out = true
	for i: int in _players.size():
		if _players[i].playing:
			_fade_slot_out(i, fade_sec)


func is_playing_music() -> bool:
	return _active_slot >= 0 and not _fading_out and _active_slot < _players.size() and _players[_active_slot].playing


func get_current_phase() -> int:
	return _current_phase


func _fade_slot_out(slot: int, duration: float) -> void:
	_kill_slot_tween(slot)
	if duration <= 0.02 or not is_inside_tree():
		_players[slot].stop()
		return
	var tw := create_tween()
	tw.tween_property(_players[slot], ^"volume_db", SILENT_DB, duration)
	tw.tween_callback(_stop_slot.bind(slot))
	_tweens[slot] = tw


func _stop_slot(slot: int) -> void:
	if slot >= 0 and slot < _players.size():
		_players[slot].stop()
		_tweens[slot] = null
	if _active_slot < 0:
		_fading_out = false


func _kill_slot_tween(slot: int) -> void:
	if slot >= 0 and slot < _tweens.size() and _tweens[slot] != null:
		_tweens[slot].kill()
		_tweens[slot] = null


func _acquire_zone_music(fade_sec: float) -> void:
	if _zone_music_held:
		return
	_zone_music_held = true
	if SceneManager != null and SceneManager.has_method(&"acquire_boss_music"):
		SceneManager.acquire_boss_music(get_instance_id(), fade_sec)


func _release_zone_music(fade_sec: float) -> void:
	if not _zone_music_held:
		return
	_zone_music_held = false
	if SceneManager != null and SceneManager.has_method(&"release_boss_music"):
		SceneManager.release_boss_music(get_instance_id(), fade_sec)
