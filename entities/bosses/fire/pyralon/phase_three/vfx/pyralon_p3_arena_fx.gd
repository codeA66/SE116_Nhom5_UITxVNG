class_name PyralonP3ArenaFx
extends Node3D
## Điều phối chung hiệu ứng môi trường Phase 3 giữa đấu trường chính và phòng thử Lab:
## - Đốt cháy rực logo đôi cánh trên sàn (blaze_intensity trên ForgedArenaFloor).
## - Vệt lửa & tro tàn bay cuộn 3D kiểu cơn bão Rồng Gió P2 (2 GPU MultiMesh, nhẹ Web/Mobile, không che tầm nhìn).

const FIRE_STREAK_SHADER := preload("res://entities/bosses/fire/pyralon/phase_three/vfx/pyralon_p3_fire_streak.gdshader")
const EMBER_ASH_SHADER := preload("res://entities/bosses/fire/pyralon/phase_three/vfx/pyralon_p3_ember_ash.gdshader")
const WING_INLAY_SHADER := preload("res://levels/zone_2_fire/level_3/pyralon_arena/presentation/pyralon_wing_inlay.gdshader")
const WING_MASK: Texture2D = preload("res://assets/models/map_fire/fire_kit/pyralon_arena/textures/pyralon_wing_mask.png")
const ARENA_FIRE_LOOP_SFX: AudioStream = preload("res://assets/audio/sfx/bosses/pyralon/phase_3/swoop_end/p3_arena_fire_loop.ogg")

const MAX_STREAKS: int = 40
const ACTIVE_STREAKS: int = 36
const MAX_ASH: int = 64
const ACTIVE_ASH: int = 56
const WIND_DIR := Vector3(0.95, 0.08, 0.28)
const FIRE_LOOP_DB: float = -10.5

var _streaks: MultiMeshInstance3D
var _ash: MultiMeshInstance3D
var _streak_mat: ShaderMaterial
var _ash_mat: ShaderMaterial
var _wing_mat: ShaderMaterial
var _fire_loop: AudioStreamPlayer
var _active: bool = false
var _blaze_value: float = 0.0
var _storm_value: float = 0.0
var _tween: Tween


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_process(false)
	set_physics_process(false)
	_build_wind_fire_meshes()
	_fire_loop = AudioStreamPlayer.new()
	_fire_loop.bus = &"SFX"
	_fire_loop.stream = ARENA_FIRE_LOOP_SFX
	_fire_loop.volume_db = -40.0
	add_child(_fire_loop)


func _exit_tree() -> void:
	if _fire_loop != null and _fire_loop.playing:
		_fire_loop.stop()


func _build_wind_fire_meshes() -> void:
	var dir := WIND_DIR.normalized()
	var bounds := AABB(Vector3(-26.0, -2.0, -26.0), Vector3(52.0, 12.0, 52.0))

	_streak_mat = ShaderMaterial.new()
	_streak_mat.shader = FIRE_STREAK_SHADER
	_streak_mat.set_shader_parameter(&"wind_direction", dir)
	_streak_mat.set_shader_parameter(&"opacity", 0.0)

	_streaks = MultiMeshInstance3D.new()
	_streaks.name = &"PhaseThreeFireStreaks"
	_streaks.multimesh = WindVfxGeometry.build_multimesh(WindVfxGeometry.strip(), MAX_STREAKS, 311)
	_streaks.multimesh.visible_instance_count = 0
	_streaks.material_override = _streak_mat
	_streaks.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_streaks.custom_aabb = bounds
	_streaks.visible = false
	add_child(_streaks)

	_ash_mat = ShaderMaterial.new()
	_ash_mat.shader = EMBER_ASH_SHADER
	_ash_mat.set_shader_parameter(&"wind_direction", dir)
	_ash_mat.set_shader_parameter(&"opacity", 0.0)

	_ash = MultiMeshInstance3D.new()
	_ash.name = &"PhaseThreeEmberAsh"
	_ash.multimesh = WindVfxGeometry.build_multimesh(WindVfxGeometry.quad(), MAX_ASH, 577)
	_ash.multimesh.visible_instance_count = 0
	_ash.material_override = _ash_mat
	_ash.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_ash.custom_aabb = bounds
	_ash.visible = false
	add_child(_ash)


func bind_wing_material(wing_mat: ShaderMaterial) -> void:
	_wing_mat = wing_mat
	if _wing_mat != null:
		_wing_mat.set_shader_parameter(&"blaze_intensity", _blaze_value)


func bind_arena_model(model: Node) -> ShaderMaterial:
	if model == null:
		return null
	var floor_mesh := model.find_child("ForgedArenaFloor", true, false) as MeshInstance3D
	if floor_mesh == null:
		return null
	var existing := floor_mesh.material_override as ShaderMaterial
	if existing != null and existing.shader == WING_INLAY_SHADER:
		bind_wing_material(existing)
		return existing
	var baked := floor_mesh.get_active_material(0) as StandardMaterial3D
	if baked == null or baked.albedo_texture == null:
		return null
	var wing_mat := ShaderMaterial.new()
	wing_mat.shader = WING_INLAY_SHADER
	wing_mat.set_shader_parameter(&"floor_texture", baked.albedo_texture)
	wing_mat.set_shader_parameter(&"wing_mask", WING_MASK)
	floor_mesh.material_override = wing_mat
	bind_wing_material(wing_mat)
	return wing_mat


func set_active(active: bool, instant: bool = false) -> void:
	_active = active
	if _tween != null:
		_tween.kill()
		_tween = null
	var target_val := 1.0 if active else 0.0
	if instant:
		_apply_progress(target_val)
		return
	_tween = create_tween().set_ignore_time_scale()
	_tween.tween_method(_apply_progress, _storm_value, target_val, 0.55 if active else 0.65)


func is_active() -> bool:
	return _active


func get_blaze_intensity() -> float:
	return _blaze_value


func get_screen_intensity() -> float:
	return _storm_value


func get_streak_count() -> int:
	if _streaks == null or not _streaks.visible or _streaks.multimesh == null:
		return 0
	return _streaks.multimesh.visible_instance_count


func get_ash_count() -> int:
	if _ash == null or not _ash.visible or _ash.multimesh == null:
		return 0
	return _ash.multimesh.visible_instance_count


func _apply_progress(value: float) -> void:
	_blaze_value = clampf(value, 0.0, 1.0)
	_storm_value = _blaze_value
	if _wing_mat != null:
		_wing_mat.set_shader_parameter(&"blaze_intensity", _blaze_value)
	var on := _storm_value > 0.01
	var s_count := roundi(float(ACTIVE_STREAKS) * _storm_value) if on else 0
	var a_count := roundi(float(ACTIVE_ASH) * _storm_value) if on else 0
	if _streak_mat != null:
		_streak_mat.set_shader_parameter(&"opacity", clampf(_storm_value * 0.88, 0.0, 0.88))
	if _ash_mat != null:
		_ash_mat.set_shader_parameter(&"opacity", clampf(_storm_value * 0.92, 0.0, 0.92))
	if _streaks != null and _streaks.multimesh != null:
		_streaks.multimesh.visible_instance_count = s_count
		_streaks.visible = s_count > 0
	if _ash != null and _ash.multimesh != null:
		_ash.multimesh.visible_instance_count = a_count
		_ash.visible = a_count > 0
	if _fire_loop != null and _fire_loop.stream != null:
		if on:
			_fire_loop.volume_db = lerpf(-34.0, FIRE_LOOP_DB, _storm_value)
			if not _fire_loop.playing:
				_fire_loop.play()
		elif _fire_loop.playing:
			_fire_loop.stop()
