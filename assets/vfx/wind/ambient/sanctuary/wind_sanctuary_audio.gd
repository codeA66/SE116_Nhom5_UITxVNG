class_name WindSanctuaryAudio
extends Node
## Quản lý âm thanh môi trường Đền Gió: gió nhẹ Phase 1, crossfade sang gió bão Phase 2,
## tiếng sấm rền xa thỉnh thoảng ở Phase 1 và sấm chớp đồng bộ theo tia chớp vòm mây Phase 2.

const SILENT_DB: float = -48.0

@export_group("Âm thanh môi trường")
@export var gentle_wind_stream: AudioStream
@export var storm_wind_stream: AudioStream
@export var thunder_streams: Array[AudioStream] = []
@export var audio_bus: StringName = &"SFX"

@export_group("Âm lượng (dB)")
@export_range(-40.0, 0.0, 0.5) var gentle_wind_db: float = -16.0
@export_range(-40.0, 0.0, 0.5) var storm_wind_db: float = -11.5
@export_range(-40.0, 0.0, 0.5) var calm_thunder_db: float = -15.5
@export_range(-40.0, 0.0, 0.5) var storm_thunder_db: float = -9.5

@export_group("Nhịp sấm xa")
@export var enable_calm_thunder: bool = true
@export_range(4.0, 60.0, 0.5) var calm_thunder_min_sec: float = 13.0
@export_range(5.0, 90.0, 0.5) var calm_thunder_max_sec: float = 24.0
@export_range(0.05, 1.5, 0.05) var flash_thunder_delay_min: float = 0.16
@export_range(0.05, 2.0, 0.05) var flash_thunder_delay_max: float = 0.36
@export_range(0.5, 10.0, 0.1) var thunder_min_cooldown: float = 2.2
@export_range(0.0, 0.25, 0.01) var thunder_pitch_variation: float = 0.07

var _gentle_player: AudioStreamPlayer
var _storm_player: AudioStreamPlayer
var _thunder_player: AudioStreamPlayer
var _rng := RandomNumberGenerator.new()

var _storm_blend: float = 0.0
var _calm_timer: float = 0.0
var _pending_flash_delay: float = -1.0
var _thunder_cooldown: float = 0.0
var _last_thunder_idx: int = -1


func _ready() -> void:
	_rng.randomize()
	_gentle_player = _make_player(&"GentleWindPlayer", gentle_wind_stream)
	_storm_player = _make_player(&"StormWindPlayer", storm_wind_stream)
	_thunder_player = _make_player(&"ThunderPlayer", null)
	_reset_calm_timer(0.55)
	apply_storm_blend(0.0)
	_update_process_state()


func _exit_tree() -> void:
	stop_all()


func apply_storm_blend(blend: float) -> void:
	_storm_blend = clampf(blend, 0.0, 1.0)
	if _gentle_player == null or _storm_player == null:
		return

	# Giữ một phần gió cao nguyên dịu bên dưới ngay cả khi bão dâng để lớp nền tự nhiên, không bị hẫng.
	var gentle_weight := lerpf(1.0, 0.22, _storm_blend)
	if gentle_wind_stream != null and gentle_weight > 0.01:
		if _gentle_player.stream != gentle_wind_stream:
			_gentle_player.stream = gentle_wind_stream
		_gentle_player.volume_db = gentle_wind_db + linear_to_db(gentle_weight)
		if not _gentle_player.playing:
			_gentle_player.play()
	elif _gentle_player.playing:
		_gentle_player.stop()

	if storm_wind_stream != null and _storm_blend > 0.005:
		if _storm_player.stream != storm_wind_stream:
			_storm_player.stream = storm_wind_stream
		# Curve sqrt giúp crossfade đều năng lượng thay vì bị tụt âm lượng ở khoảng giữa.
		_storm_player.volume_db = storm_wind_db + linear_to_db(sqrt(_storm_blend))
		if not _storm_player.playing:
			_storm_player.play()
	elif _storm_player.playing:
		_storm_player.stop()

	_update_process_state()


## Nhận tín hiệu tia chớp vòm mây Phase 2 để hẹn tiếng sấm xa theo độ trễ ánh sáng -> âm thanh.
func notify_lightning_flash() -> void:
	if thunder_streams.is_empty():
		return
	var d_min := maxf(flash_thunder_delay_min, 0.01)
	var d_max := maxf(flash_thunder_delay_max, d_min)
	_pending_flash_delay = _rng.randf_range(d_min, d_max)
	set_process(true)


func play_thunder_now(is_storm: bool = false) -> bool:
	if _thunder_player == null or thunder_streams.is_empty():
		return false
	if _thunder_cooldown > 0.0:
		return false
	var stream := _pick_thunder_stream()
	if stream == null:
		return false
	var base_db := lerpf(calm_thunder_db, storm_thunder_db, 1.0 if is_storm else _storm_blend)
	_thunder_player.stream = stream
	_thunder_player.volume_db = base_db + _rng.randf_range(-1.5, 1.0)
	var pv := clampf(thunder_pitch_variation, 0.0, 0.3)
	_thunder_player.pitch_scale = maxf(0.5, 1.0 + _rng.randf_range(-pv, pv))
	_thunder_player.play()
	_thunder_cooldown = maxf(thunder_min_cooldown, 0.2)
	_update_process_state()
	return true


func stop_all() -> void:
	_pending_flash_delay = -1.0
	_thunder_cooldown = 0.0
	if _gentle_player != null:
		_gentle_player.stop()
	if _storm_player != null:
		_storm_player.stop()
	if _thunder_player != null:
		_thunder_player.stop()
	set_process(false)


func is_gentle_wind_playing() -> bool:
	return _gentle_player != null and _gentle_player.playing


func is_storm_wind_playing() -> bool:
	return _storm_player != null and _storm_player.playing


func is_thunder_playing() -> bool:
	return _thunder_player != null and _thunder_player.playing


func _process(delta: float) -> void:
	if _thunder_cooldown > 0.0:
		_thunder_cooldown = maxf(_thunder_cooldown - delta, 0.0)

	if _pending_flash_delay >= 0.0:
		_pending_flash_delay -= delta
		if _pending_flash_delay <= 0.0:
			_pending_flash_delay = -1.0
			play_thunder_now(true)

	# Ở Phase 1 (_storm_blend thấp), thỉnh thoảng điểm một tiếng sấm rền rất xa tạo không khí Đền Gió trên cao.
	if enable_calm_thunder and not thunder_streams.is_empty() and _storm_blend < 0.35:
		_calm_timer -= delta
		if _calm_timer <= 0.0:
			play_thunder_now(false)
			_reset_calm_timer(1.0)

	_update_process_state()


func _make_player(node_name: StringName, stream: AudioStream) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.name = node_name
	p.bus = audio_bus
	p.stream = stream
	p.volume_db = SILENT_DB
	add_child(p)
	return p


func _pick_thunder_stream() -> AudioStream:
	var count := thunder_streams.size()
	if count == 0:
		return null
	if count == 1:
		return thunder_streams[0]
	var idx := _rng.randi_range(0, count - 1)
	if idx == _last_thunder_idx:
		idx = (idx + 1) % count
	_last_thunder_idx = idx
	return thunder_streams[idx]


func _reset_calm_timer(scale: float) -> void:
	var lo := maxf(calm_thunder_min_sec, 0.2)
	var hi := maxf(calm_thunder_max_sec, lo + 0.1)
	_calm_timer = _rng.randf_range(lo, hi) * clampf(scale, 0.25, 1.5)


func _update_process_state() -> void:
	var needs_calm := enable_calm_thunder and not thunder_streams.is_empty() and _storm_blend < 0.35
	var needs_tick := needs_calm or _pending_flash_delay >= 0.0 or _thunder_cooldown > 0.0
	set_process(needs_tick)
