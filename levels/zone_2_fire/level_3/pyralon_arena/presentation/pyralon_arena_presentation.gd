extends Node3D
## Dàn cảnh và vật liệu Map Lửa cho Đỉnh Lò Hỏa Ưng (Pyralon): 8 chậu trụ góc, 8 đuốc tường và ánh sáng theo pha.

const HEAT_SHADER: Shader = preload("res://assets/shaders/fire/flame/flame_cards.gdshader")
const ENVIRONMENT_SHADER: Shader = preload("res://levels/zone_2_fire/level_3/pyralon_arena/presentation/pyralon_arena_environment.gdshader")
const WING_INLAY_SHADER: Shader = preload("res://levels/zone_2_fire/level_3/pyralon_arena/presentation/pyralon_wing_inlay.gdshader")
const WING_MASK: Texture2D = preload("res://assets/models/map_fire/fire_kit/pyralon_arena/textures/pyralon_wing_mask.png")
const FURNACE_AMBIENCE_STREAM: AudioStream = preload("res://assets/audio/ambience/pyralon_arena/pyralon_furnace_ambience.ogg")
const WING_SWEEP_STREAM: AudioStream = preload("res://assets/audio/ambience/pyralon_arena/pyralon_floor_wing_sweep.ogg")

const PILLAR_COUNT := 8
const ARENA_SCALE := 1.0
const WALL_TORCH_FACES: Array[int] = [1, 2, 3, 5]
const ENVIRONMENT_SURFACES: Dictionary[StringName, int] = {
	&"MoltenRock": 0,
	&"LavaCascade": 1,
	&"FurnaceHeat": 2,
}
const ASH_AMBIENT := Color(0.71, 0.75, 0.83)
const FIRE_AMBIENT := Color(0.79, 0.75, 0.71)
const ASH_FOG := Color(0.20, 0.22, 0.29)
const FIRE_FOG := Color(0.37, 0.16, 0.09)

@export_group("Lighting")
@export_range(0.0, 4.0, 0.05) var idle_flame_power: float = 1.1
@export_range(0.0, 4.0, 0.05) var fight_flame_power: float = 1.85
@export_range(0.0, 4.0, 0.05) var phase_two_flame_power: float = 3.1
@export_range(0.05, 0.5, 0.01) var flame_spacing: float = 0.14
@export_range(0.2, 4.0, 0.05) var heat_wave_duration: float = 1.55
@export_range(0.0, 1.0, 0.05) var phase_one_environment_heat: float = 0.20
@export_range(0.0, 1.0, 0.05) var phase_two_environment_heat: float = 1.0
@export_range(0.2, 4.0, 0.05) var wing_sweep_duration: float = 1.55
@export_range(0.0, 4.0, 0.05) var wing_sweep_gain: float = 1.30

var _pyralon: Pyralon
var _flames: Array[Node3D] = []
var _lamps: Array[OmniLight3D] = []
var _rise: Array[CPUParticles3D] = []
var _flame_scales: Array[float] = []
var _lamp_scales: Array[float] = []
var _ash_rain: CPUParticles3D
var _environment_materials: Array[ShaderMaterial] = []
var _environment_heat: float = 0.0
var _environment_tween: Tween
var _lighting_tween: Tween
var _wing_material: ShaderMaterial
var _wing_tween: Tween
var _p3_fx: PyralonP3ArenaFx
var _phase_surge_started: bool = false
var _arena_audio: FireArenaAudio

@onready var _fight: BossFight = $"../PyralonFight"
@onready var _intro: CameraCutscene = $"../PyralonIntro"
@onready var _model: Node3D = $"../Architecture/ArenaModel"
@onready var _air: WorldEnvironment = $"../FireLighting/Air"
@onready var _skylight: DirectionalLight3D = $"../FireLighting/Skylight"
@onready var _lava_rim: DirectionalLight3D = $"../FireLighting/LavaRim"
@onready var _exit_light: OmniLight3D = $ExitBeacon


func _ready() -> void:
	_build_vfx()
	_setup_environment()
	_setup_wing_inlay()
	_p3_fx = PyralonP3ArenaFx.new()
	_p3_fx.name = &"PyralonP3ArenaFx"
	_p3_fx.position = Vector3(0.0, 0.32, 0.0)
	add_child(_p3_fx)
	if _wing_material != null:
		_p3_fx.bind_wing_material(_wing_material)
	else:
		_wing_material = _p3_fx.bind_arena_model(_model)
	_arena_audio = FireArenaAudio.new()
	_arena_audio.name = &"FireArenaAudio"
	_arena_audio.include_lava_cascade = true
	_arena_audio.extra_loop_stream = FURNACE_AMBIENCE_STREAM
	_arena_audio.initial_heat = -1.0 if _fight.is_defeated else 0.15
	add_child(_arena_audio)
	_arena_audio.bind_gate(get_node_or_null(^"../EntryGate"))
	_pyralon = _fight.boss as Pyralon
	_fight.started.connect(_on_fight_started)
	_fight.defeated.connect(_on_defeated)
	_intro.started.connect(_on_intro_started)
	_intro.shot_reached.connect(_on_intro_shot_reached)
	_intro.finished.connect(_on_intro_finished)
	for index: int in _flames.size():
		_set_brazier(idle_flame_power, index)
	_apply_environment_heat(0.0 if _fight.is_defeated else phase_one_environment_heat)
	if _fight.is_defeated:
		_set_cool_room()
		_exit_light.light_energy = 2.8


func is_phase_two_lit() -> bool:
	return _phase_surge_started


func _on_intro_started() -> void:
	if is_instance_valid(_pyralon):
		_pyralon.start_boss_music(0)
	if _arena_audio != null:
		_arena_audio.set_heat_level(0.35, 0.9)
	var cue: Tween = _begin_lighting_cue()
	for index: int in _flames.size():
		var delay: float = float(index % PILLAR_COUNT) * flame_spacing
		cue.tween_method(_set_brazier.bind(index), idle_flame_power, fight_flame_power, 0.55).set_delay(delay)
		if _arena_audio != null and index < PILLAR_COUNT:
			cue.tween_callback(_arena_audio.play_brazier_ignite.bind(_flames[index].global_position, 0.18)).set_delay(delay)


func _on_intro_shot_reached() -> void:
	if is_instance_valid(_pyralon) and _pyralon.boss_title != null:
		BossTitleOverlay.present(self, _pyralon.boss_title)


func _on_intro_finished() -> void:
	_set_torch_power(fight_flame_power)


func _on_fight_started(boss: Node3D) -> void:
	var pyralon := boss as Pyralon
	_pyralon = pyralon
	if pyralon != null:
		pyralon.start_boss_music()
		if pyralon.phase and pyralon.phase.framing:
			pyralon.phase.framing.shot_reached.connect(_start_phase_surge, CONNECT_ONE_SHOT)
		if pyralon.phase:
			pyralon.phase.finished.connect(_on_phase_changed.bind(pyralon), CONNECT_ONE_SHOT)
		if pyralon.state_machine:
			pyralon.state_machine.state_changed.connect(_on_boss_state_changed)
		if pyralon.has_signal(&"phase_three_changed") and not pyralon.is_connected(&"phase_three_changed", _on_phase_three_changed):
			pyralon.connect(&"phase_three_changed", _on_phase_three_changed)
	_set_torch_power(fight_flame_power)


func _on_phase_three_changed(active: bool) -> void:
	if _p3_fx != null:
		_p3_fx.set_active(active, false)
	if active:
		_start_phase_surge()
		_tween_environment_heat(phase_two_environment_heat)
		for index: int in _flames.size():
			_set_brazier(phase_two_flame_power * 1.18, index)
		if _ash_rain != null:
			_ash_rain.emitting = true


func _on_phase_changed(pyralon: Pyralon) -> void:
	if pyralon.phase and pyralon.phase.is_in_phase_two:
		_start_phase_surge()
		_tween_environment_heat(phase_two_environment_heat)
		_play_wing_sweep()


func _on_boss_state_changed(_from: StringName, next: StringName) -> void:
	if next == &"PyralonTransformation":
		_start_phase_surge()
	elif next == &"PyralonTrueDeath":
		_set_cool_room()


func _start_phase_surge() -> void:
	if _phase_surge_started:
		return
	_phase_surge_started = true
	if _arena_audio != null:
		_arena_audio.set_heat_level(1.0, 1.2)
	var rise: Tween = _begin_lighting_cue()
	for index: int in _flames.size():
		var delay: float = float(index % PILLAR_COUNT) * 0.10
		rise.tween_method(_set_brazier.bind(index), fight_flame_power, phase_two_flame_power, 0.45).set_delay(delay)
		if _arena_audio != null and index < PILLAR_COUNT:
			rise.tween_callback(_arena_audio.play_brazier_ignite.bind(_flames[index].global_position, 0.15)).set_delay(delay)
	if _ash_rain != null:
		_ash_rain.emitting = true


func _on_defeated() -> void:
	_set_cool_room()
	_exit_light.light_energy = 2.8


func _set_cool_room() -> void:
	if _p3_fx != null:
		_p3_fx.set_active(false, false)
	if _arena_audio != null:
		_arena_audio.set_heat_level(-1.0, 1.5)
	if _wing_tween:
		_wing_tween.kill()
	_end_wing_sweep()
	_tween_environment_heat(0.0)
	if _lighting_tween:
		_lighting_tween.kill()
	for index: int in _flames.size():
		_set_brazier(idle_flame_power * 0.4, index)
	if _ash_rain != null:
		_ash_rain.emitting = false


func _set_torch_power(power: float) -> void:
	var cue: Tween = _begin_lighting_cue()
	for index: int in _flames.size():
		cue.tween_method(_set_brazier.bind(index), idle_flame_power, power, 0.65)


func _begin_lighting_cue() -> Tween:
	if _lighting_tween:
		_lighting_tween.kill()
	_lighting_tween = create_tween().set_parallel(true).set_ignore_time_scale()
	return _lighting_tween


func _set_brazier(power: float, index: int) -> void:
	var flame: Node3D = _flames[index]
	var on: bool = power > 0.03
	var scale_k: float = _flame_scales[index]
	flame.visible = on
	flame.scale = Vector3(0.92 * scale_k, clampf(power * 0.44, 0.20, 1.45) * scale_k, 0.92 * scale_k)
	_lamps[index].light_energy = power * _lamp_scales[index]
	_rise[index].emitting = on


func _build_vfx() -> void:
	var flame_material := ShaderMaterial.new()
	flame_material.shader = HEAT_SHADER
	var pillar_mesh := QuadMesh.new()
	pillar_mesh.size = Vector2(1.85, 3.0)
	pillar_mesh.material = flame_material
	var wall_mesh := QuadMesh.new()
	wall_mesh.size = Vector2(0.85, 1.45)
	wall_mesh.material = flame_material

	var spark_material := StandardMaterial3D.new()
	spark_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	spark_material.vertex_color_use_as_albedo = true
	spark_material.emission_enabled = true
	spark_material.emission = Color(1.0, 0.22, 0.02)
	spark_material.emission_energy_multiplier = 1.3
	var spark_mesh := BoxMesh.new()
	spark_mesh.size = Vector3(0.035, 0.12, 0.035)
	spark_mesh.material = spark_material

	# 8 chậu đuốc trên đỉnh trụ góc
	var r_pillar := (18.58 * ARENA_SCALE) / cos(PI / 8.0)
	for m: int in PILLAR_COUNT:
		var ang := float(m) * (PI / 4.0) - (PI / 8.0)
		var point := Vector3(r_pillar * cos(ang), 4.66, -r_pillar * sin(ang))
		_add_torch_flame(point, pillar_mesh, spark_mesh, 0.72, 0.80, 9.0, 10)

	# 8 đuốc cắm trên 4 mặt tường đặc
	for k: int in WALL_TORCH_FACES:
		var ang := float(k) * (PI / 4.0)
		var nx := cos(ang)
		var ny := sin(ang)
		var tx := -ny
		var ty := nx
		for s_off: float in [-3.2 * ARENA_SCALE, 3.2 * ARENA_SCALE]:
			var bx := 17.44 * ARENA_SCALE * nx + tx * s_off
			var by := 17.44 * ARENA_SCALE * ny + ty * s_off
			var point := Vector3(bx, 3.42, -by)
			_add_torch_flame(point, wall_mesh, spark_mesh, 0.85, 0.65, 7.5, 6)

	# Mưa tro tàn rơi từ trên cao khi vào Phase 2
	_ash_rain = CPUParticles3D.new()
	_ash_rain.emitting = false
	_ash_rain.one_shot = false
	_ash_rain.amount = 48
	_ash_rain.lifetime = 3.2
	_ash_rain.mesh = spark_mesh
	_ash_rain.position = Vector3(0.0, 14.0, 0.0)
	_ash_rain.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_ash_rain.emission_box_extents = Vector3(16.0, 1.5, 16.0)
	_ash_rain.direction = Vector3(0.15, -1.0, 0.08).normalized()
	_ash_rain.spread = 18.0
	_ash_rain.initial_velocity_min = 2.2
	_ash_rain.initial_velocity_max = 4.6
	_ash_rain.gravity = Vector3(0.0, -0.4, 0.0)
	_ash_rain.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_ash_rain)


func _add_torch_flame(
	point: Vector3,
	flame_mesh: QuadMesh,
	spark_mesh: BoxMesh,
	flame_scale: float,
	lamp_scale: float,
	lamp_radius: float,
	ember_count: int
) -> void:
	var flame := Node3D.new()
	flame.position = point
	add_child(flame)
	for card: int in 2:
		var leaf := MeshInstance3D.new()
		leaf.mesh = flame_mesh
		leaf.position.y = flame_mesh.size.y * 0.5 - 0.05
		leaf.rotation.y = 0.35 + float(card) * PI * 0.5
		leaf.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		flame.add_child(leaf)
	_flames.append(flame)
	_flame_scales.append(flame_scale)
	_lamps.append(_make_light(point + Vector3.UP * 0.8, Color(1.0, 0.45, 0.16), lamp_radius))
	_lamp_scales.append(lamp_scale)

	var embers := CPUParticles3D.new()
	embers.emitting = false
	embers.one_shot = false
	embers.amount = ember_count
	embers.lifetime = 1.4
	embers.mesh = spark_mesh
	embers.position = point
	embers.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	embers.emission_box_extents = Vector3(0.28, 0.10, 0.28)
	embers.direction = Vector3.UP
	embers.spread = 22.0
	embers.initial_velocity_min = 0.4
	embers.initial_velocity_max = 1.6
	embers.gravity = Vector3(0.10, 0.45, 0.05)
	embers.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(embers)
	_rise.append(embers)


func _setup_environment() -> void:
	# Scene khác hoặc lần chơi lại không kế thừa nhiệt độ của lượt hiện tại.
	_air.environment = _air.environment.duplicate() as Environment
	for mesh_name: String in ["ForgeArchitecture", "FurnaceEmbers"]:
		var mesh := _model.find_child(mesh_name, true, false) as MeshInstance3D
		if mesh == null:
			continue
		for surface: int in mesh.mesh.get_surface_count():
			var source := mesh.get_active_material(surface) as StandardMaterial3D
			if source == null:
				continue
			var surface_name := StringName(source.resource_name)
			if not ENVIRONMENT_SURFACES.has(surface_name):
				continue
			var heated := ShaderMaterial.new()
			heated.shader = ENVIRONMENT_SHADER
			heated.set_shader_parameter(&"surface_kind", ENVIRONMENT_SURFACES[surface_name])
			if source.albedo_texture:
				heated.set_shader_parameter(&"lava_pattern", source.albedo_texture)
			mesh.set_surface_override_material(surface, heated)
			_environment_materials.append(heated)
		if mesh_name == "FurnaceEmbers":
			mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _tween_environment_heat(target_heat: float) -> void:
	if _environment_tween:
		_environment_tween.kill()
	if is_equal_approx(_environment_heat, target_heat):
		return
	_environment_tween = create_tween().set_ignore_time_scale()
	_environment_tween.set_trans(Tween.TRANS_SINE)
	_environment_tween.tween_method(_apply_environment_heat, _environment_heat, target_heat, heat_wave_duration)


func _apply_environment_heat(heat: float) -> void:
	_environment_heat = heat
	for material: ShaderMaterial in _environment_materials:
		material.set_shader_parameter(&"environment_heat", heat)
	var environment := _air.environment
	environment.ambient_light_color = ASH_AMBIENT.lerp(FIRE_AMBIENT, heat)
	environment.ambient_light_energy = lerpf(0.62, 0.49, heat)
	environment.fog_light_color = ASH_FOG.lerp(FIRE_FOG, heat)
	environment.fog_light_energy = lerpf(0.46, 0.58, heat)
	environment.fog_density = lerpf(0.0018, 0.0029, heat)
	_skylight.light_energy = lerpf(0.78, 0.53, heat)
	_lava_rim.light_energy = lerpf(0.15, 0.64, heat)


func _setup_wing_inlay() -> void:
	var floor_mesh := _model.find_child("ForgedArenaFloor", true, false) as MeshInstance3D
	if floor_mesh == null:
		return
	var baked := floor_mesh.get_active_material(0) as StandardMaterial3D
	if baked == null or baked.albedo_texture == null:
		return
	_wing_material = ShaderMaterial.new()
	_wing_material.shader = WING_INLAY_SHADER
	_wing_material.set_shader_parameter(&"floor_texture", baked.albedo_texture)
	_wing_material.set_shader_parameter(&"wing_mask", WING_MASK)
	floor_mesh.material_override = _wing_material


func _play_wing_sweep() -> void:
	if _arena_audio != null:
		_arena_audio.play_one_shot_at(WING_SWEEP_STREAM, Vector3.ZERO, 1.5, 1.0)
	if _wing_material == null or wing_sweep_gain <= 0.0:
		return
	# Quét sau khi camera biến hình trả góc gameplay để thấy trọn luồng sáng.
	_wing_material.set_shader_parameter(&"sweep_gain", wing_sweep_gain)
	_wing_tween = create_tween().set_ignore_time_scale()
	_wing_tween.tween_method(_set_wing_sweep_position, -0.2, 1.2, wing_sweep_duration)
	_wing_tween.tween_callback(_end_wing_sweep)


func _set_wing_sweep_position(sweep: float) -> void:
	_wing_material.set_shader_parameter(&"sweep_position", sweep)


func _end_wing_sweep() -> void:
	_wing_tween = null
	if _wing_material:
		_wing_material.set_shader_parameter(&"sweep_gain", 0.0)


func _make_light(point: Vector3, tint: Color, radius: float) -> OmniLight3D:
	var lamp := OmniLight3D.new()
	lamp.position = point
	lamp.light_color = tint
	lamp.light_energy = 0.0
	lamp.omni_range = radius
	lamp.omni_attenuation = 1.25
	lamp.shadow_enabled = false
	add_child(lamp)
	return lamp
