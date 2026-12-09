extends Node3D
## Đồng bộ nhịp lụa, chuông, không khí gió và leo thang môi trường theo phase của boss trên Đền Gió.

const CYCLE: StringName = &"storm_cycle"
const CLOTH_CULL_MARGIN: float = 1.4
const STORM_FX_SCRIPT := preload("res://assets/vfx/wind/ambient/sanctuary/wind_sanctuary_storm_fx.gd")

@export_group("Điện thờ")
@export var shrine: Node3D
@export var storm_vault: MeshInstance3D
@export var silk_material: ShaderMaterial
@export var storm_material: ShaderMaterial

@export_group("Cơn gió")
@export_range(2.0, 60.0, 0.1) var cycle_seconds: float = 6.0
@export_range(0.0, 15.0, 0.1) var bell_sway_degrees: float = 6.5

@export_group("Sấm chớp Phase 2")
## Khoảng nghỉ tối thiểu giữa 2 đợt nháy sấm xa ở Phase 2 (s).
@export_range(0.8, 12.0, 0.1) var lightning_interval_min: float = 2.0
## Khoảng nghỉ tối đa giữa 2 đợt nháy sấm xa ở Phase 2 (s).
@export_range(1.2, 18.0, 0.1) var lightning_interval_max: float = 4.2

var _bells: Array[Node3D] = []
var _silk: ShaderMaterial
var _storm: ShaderMaterial
var _storm_fx: Node3D
var _storm_tier: int = 0
var _target_blend: float = 0.0
var _storm_blend: float = 0.0
var _last_applied_blend: float = -1.0
var _blend_rate: float = 0.55

var _base_cycle_seconds: float = 6.0
var _base_bell_sway: float = 6.5
var _base_flutter_height: float = 0.60
var _base_wind_speed: float = 5.0
var _base_streak_count: int = 9
var _base_streak_opacity: float = 0.57
var _base_streak_brightness: float = 0.90
var _base_streak_length: float = 3.1
var _base_curl_fraction: float = 0.0
var _base_leaf_count: int = 12
var _base_leaf_flutter: float = 0.5
var _base_leaf_tumble: float = 5.0

var _gust_phase: float = 0.0:
	set(value):
		_gust_phase = value
		_apply_gust(value)

@onready var _motion: AnimationPlayer = $Motion
@onready var _crosswind: AmbientWind = get_node_or_null("Crosswind") as AmbientWind
@onready var _audio: WindSanctuaryAudio = get_node_or_null("SanctuaryAudio") as WindSanctuaryAudio


func _ready() -> void:
	add_to_group(&"wind_sanctuary_ambience")
	set_process(false)
	if shrine == null or storm_vault == null or silk_material == null or storm_material == null:
		push_warning("Thiếu node hoặc material cho gió điện thờ.")
		return

	_silk = silk_material.duplicate() as ShaderMaterial
	_storm = storm_material.duplicate() as ShaderMaterial
	for child: Node in shrine.get_children():
		if child is MeshInstance3D and child.name.begins_with("TornSilk_"):
			var cloth: MeshInstance3D = child as MeshInstance3D
			cloth.material_override = _silk
			# Đuôi lụa có thể vươn ra ngoài hộp bao gốc ở rìa camera.
			cloth.extra_cull_margin = CLOTH_CULL_MARGIN
		elif child is Node3D and child.name.begins_with("BellPivot_"):
			_bells.append(child as Node3D)
	storm_vault.material_override = _storm

	_cache_baseline_values()
	_storm_fx = STORM_FX_SCRIPT.new()
	_storm_fx.name = &"StormFx"
	add_child(_storm_fx)
	_storm_fx.call(&"setup", self, _storm)
	_storm_fx.call(&"set_lightning_intervals", lightning_interval_min, lightning_interval_max)
	if _audio != null and _storm_fx.has_signal(&"lightning_flashed"):
		_storm_fx.connect(&"lightning_flashed", _audio.notify_lightning_flash)

	# Clip dài một đơn vị để chỉnh chu kỳ mà không phải dời keyframe.
	_motion.speed_scale = 1.0 / maxf(cycle_seconds, 2.0)
	_motion.play(CYCLE)
	_apply_gust(0.0)


func set_storm_tier(tier: int, transition_sec: float = 1.8) -> void:
	_storm_tier = clampi(tier, 0, 1)
	_target_blend = 1.0 if _storm_tier > 0 else 0.0
	_blend_rate = 1.0 / maxf(transition_sec, 0.05)
	if transition_sec <= 0.05:
		_storm_blend = _target_blend
		_apply_storm_blend(_storm_blend)
	set_process(_storm_blend > 0.001 or _target_blend > 0.001)


func get_storm_tier() -> int:
	return _storm_tier


func get_storm_fx() -> Node3D:
	return _storm_fx


func _process(delta: float) -> void:
	if not is_equal_approx(_storm_blend, _target_blend):
		_storm_blend = move_toward(_storm_blend, _target_blend, _blend_rate * delta)
	if absf(_storm_blend - _last_applied_blend) > 0.001:
		_apply_storm_blend(_storm_blend)
	if _storm_fx != null and _storm_blend > 0.01:
		var w_dir := _crosswind.wind_direction if _crosswind != null else Vector3.RIGHT
		_storm_fx.step_fx(delta, w_dir)
	elif is_equal_approx(_storm_blend, _target_blend) and _target_blend <= 0.001:
		set_process(false)


func _cache_baseline_values() -> void:
	_base_cycle_seconds = cycle_seconds
	_base_bell_sway = bell_sway_degrees
	var flutter_height: Variant = _silk.get_shader_parameter(&"flutter_height")
	if flutter_height is float:
		_base_flutter_height = flutter_height
	if _crosswind != null:
		_base_wind_speed = _crosswind.wind_speed
		_base_streak_count = _crosswind.streak_count
		_base_streak_opacity = _crosswind.streak_opacity
		_base_streak_brightness = _crosswind.streak_brightness
		_base_streak_length = _crosswind.streak_length
		_base_curl_fraction = _crosswind.curl_fraction
		_base_leaf_count = _crosswind.leaf_count
		_base_leaf_flutter = _crosswind.leaf_flutter
		_base_leaf_tumble = _crosswind.leaf_tumble_speed


func _apply_storm_blend(b: float) -> void:
	_last_applied_blend = b
	var cur_cycle := lerpf(_base_cycle_seconds, 3.6, b)
	cycle_seconds = cur_cycle
	bell_sway_degrees = lerpf(_base_bell_sway, 11.0, b)
	if _motion != null:
		_motion.speed_scale = 1.0 / maxf(cur_cycle, 2.0)
	if _silk != null:
		_silk.set_shader_parameter(&"flutter_height", lerpf(_base_flutter_height, 0.88, b))
	if _storm != null:
		_storm.set_shader_parameter(&"storm_darken", lerpf(0.0, 0.24, b))
		_storm.set_shader_parameter(&"drift_amount", lerpf(0.024, 0.036, b))
		_storm.set_shader_parameter(&"drift_speed_mult", lerpf(1.0, 1.65, b))
	if _crosswind != null:
		_crosswind.wind_speed = lerpf(_base_wind_speed, 11.5, b)
		_crosswind.streak_count = roundi(lerpf(float(_base_streak_count), 24.0, b))
		_crosswind.streak_opacity = lerpf(_base_streak_opacity, 0.78, b)
		_crosswind.streak_brightness = lerpf(_base_streak_brightness, 1.35, b)
		_crosswind.streak_length = lerpf(_base_streak_length, 4.6, b)
		_crosswind.curl_fraction = lerpf(_base_curl_fraction, 0.28, b)
		_crosswind.leaf_count = roundi(lerpf(float(_base_leaf_count), 24.0, b))
		_crosswind.leaf_flutter = lerpf(_base_leaf_flutter, 0.95, b)
		_crosswind.leaf_tumble_speed = lerpf(_base_leaf_tumble, 9.0, b)
	if _storm_fx != null:
		_storm_fx.apply_tier_blend(b)
	if _audio != null:
		_audio.apply_storm_blend(b)


func _apply_gust(phase: float) -> void:
	if _silk == null:
		return
	_silk.set_shader_parameter(&"cycle_phase", phase)
	for index: int in range(_bells.size()):
		var delay: float = float(index) * 0.035
		var bell_phase: float = fposmod(phase - delay, 1.0)
		var envelope: float = smoothstep(0.09, 0.31, bell_phase) * (1.0 - smoothstep(0.43, 0.76, bell_phase))
		# Hai nhịp mỗi vòng 6 giây để chuông giữ tốc độ đung đưa cũ.
		var swing: float = sin(TAU * (bell_phase * 2.0 + delay))
		_bells[index].rotation_degrees.z = bell_sway_degrees * (0.12 + 0.88 * envelope) * swing
