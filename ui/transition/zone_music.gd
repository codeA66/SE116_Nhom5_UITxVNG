class_name ZoneMusic
extends AudioStreamPlayer
## Giữ một bộ phát qua các scene để các tier dùng chung bản nhạc và vị trí phát.

var _target_track: AudioStream
var _volume_tween: Tween


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	bus = &"Music"
	if OS.has_feature("web"):
		# Godot Web ở chế độ Sample cộng cả khoảng tạm dừng cũ khi tiếp tục lần kế.
		playback_type = AudioServer.PLAYBACK_TYPE_STREAM


func suspend_for_loading() -> void:
	_cancel_fade()
	if _target_track == null:
		_clear_track()
	elif has_stream_playback():
		stream_paused = true


func follow_track(track: AudioStream, duration: float) -> void:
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


func _cancel_fade() -> void:
	if _volume_tween != null:
		_volume_tween.kill()
		_volume_tween = null


func _clear_track() -> void:
	stop()
	stream = null
	stream_paused = false
