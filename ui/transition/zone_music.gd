class_name ZoneMusic
extends AudioStreamPlayer
## Giữ một bộ phát qua các scene để các tier dùng chung bản nhạc và vị trí phát.

var _target_track: AudioStream
var _volume_tween: Tween
var _boss_locks: Array[int] = []
var _suspended_for_loading: bool = false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	bus = &"Music"
	if OS.has_feature("web"):
		# Godot Web ở chế độ Sample cộng cả khoảng tạm dừng cũ khi tiếp tục lần kế.
		playback_type = AudioServer.PLAYBACK_TYPE_STREAM


func suspend_for_loading() -> void:
	_suspended_for_loading = true
	_cancel_fade()
	if _target_track == null:
		_clear_track()
	elif has_stream_playback():
		stream_paused = true


func follow_track(track: AudioStream, duration: float) -> void:
	_suspended_for_loading = false
	if not _boss_locks.is_empty():
		_target_track = track
		_cancel_fade()
		if track == null:
			_clear_track()
		elif has_stream_playback():
			stream_paused = true
			volume_linear = 0.0
		return
	if track == _target_track and not stream_paused:
		return
	_target_track = track
	_cancel_fade()
	if track == null:
		if stream_paused or not has_stream_playback():
			_clear_track()
		else:
			_fade_to(0.0, duration)
		return
	if stream != track or not has_stream_playback():
		stream = track
		stream_paused = false
		volume_linear = 0.0
		play()
	elif stream_paused:
		volume_linear = 0.0
		stream_paused = false
	_fade_to(1.0, duration)


func acquire_boss_music(owner_id: int, fade_sec: float = 0.6) -> void:
	if not _boss_locks.has(owner_id):
		_boss_locks.append(owner_id)
	_cancel_fade()
	if has_stream_playback() and not stream_paused:
		_fade_to(0.0, maxf(fade_sec, 0.0))


func release_boss_music(owner_id: int, fade_sec: float = 1.0) -> void:
	_boss_locks.erase(owner_id)
	if not _boss_locks.is_empty() or _suspended_for_loading or _target_track == null:
		return
	_cancel_fade()
	if stream != _target_track or not has_stream_playback():
		stream = _target_track
		stream_paused = false
		volume_linear = 0.0
		play()
	elif stream_paused:
		volume_linear = 0.0
		stream_paused = false
	_fade_to(1.0, maxf(fade_sec, 0.0))


func is_overridden_by_boss() -> bool:
	return not _boss_locks.is_empty()


func _fade_to(gain: float, duration: float) -> void:
	if duration <= 0.0:
		volume_linear = gain
		_on_fade_finished()
		return
	_volume_tween = create_tween()
	_volume_tween.tween_property(self, ^"volume_linear", gain, duration)
	_volume_tween.finished.connect(_on_fade_finished)


func _on_fade_finished() -> void:
	_volume_tween = null
	if _target_track == null:
		_clear_track()
	elif not _boss_locks.is_empty() and has_stream_playback():
		stream_paused = true


func _cancel_fade() -> void:
	if _volume_tween != null:
		_volume_tween.kill()
		_volume_tween = null


func _clear_track() -> void:
	stop()
	stream = null
	stream_paused = false
