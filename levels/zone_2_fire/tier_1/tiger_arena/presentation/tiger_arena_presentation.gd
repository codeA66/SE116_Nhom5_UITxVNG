extends Node3D
## Dàn cảnh cho Hổ Lửa cùng các tín hiệu của trận để nhịp mở màn không tách khỏi luồng chơi.

const HEAT_SHADER: Shader = preload("res://assets/shaders/fire/flame/flame_cards.gdshader")
const MAGMA_SHADER: Shader = preload("res://levels/zone_2_fire/tier_1/tiger_arena/presentation/tiger_arena_magma.gdshader")
const DUST_TEXTURE: Texture2D = preload("res://assets/vfx/shared/charms/charm_ultimate/shot/residue/skystrike_dust.png")
const BRAZIER_POINTS: Array[Vector3] = [
	Vector3(-17.4, 2.36, 17.5), Vector3(17.4, 2.36, 17.5),
	Vector3(-17.4, 2.36, -17.5), Vector3(17.4, 2.36, -17.5),
]
const BASIN_FLOW := Vector2(0.012, 0.0028)
const CASCADE_FLOW := Vector2(0.0, -0.066)
const FLOOR_HEIGHT := 0.32
const BURST_FLASH_TIME := 0.40


@export_group("Intro")
@export var cage_wait_position: Vector3 = Vector3(0.0, 0.32, -21.9)
@export var cage_mouth_position: Vector3 = Vector3(0.0, 2.6, -18.8)
@export_range(0.2, 2.0, 0.01) var jump_duration: float = 0.77
@export_range(0.0, 4.0, 0.05) var jump_height: float = 1.16
@export_range(0.05, 1.0, 0.01) var flame_spacing: float = 0.28
@export_range(0.1, 2.5, 0.05) var warning_time: float = 0.78
@export var intro_pounce_clip: StringName = &"Leaper"
@export var intro_roar_clip: StringName = &"Roaring"
@export_group("Lighting")
@export_range(0.0, 4.0, 0.05) var idle_flame_power: float = 1.4
@export_range(0.0, 4.0, 0.05) var fight_flame_power: float = 2.1
@export_range(0.0, 4.0, 0.05) var phase_two_flame_power: float = 3.0
@export_range(0.0, 1.0, 0.05) var cage_trauma: float = 0.45
@export var cage_rattle_sound: AudioStream = preload("res://assets/audio/sfx/bosses/fire_sabretooth/phase_1/core/cage_rattle.ogg")
@export var cage_hit_sound: AudioStream = preload("res://assets/audio/sfx/bosses/fire_sabretooth/phase_1/core/cage_smash.ogg")
@export var landing_sound: AudioStream = preload("res://assets/audio/sfx/bosses/fire_sabretooth/phase_1/core/intro_land.ogg")
@export var intro_roar_sound: AudioStream = preload("res://assets/audio/sfx/bosses/fire_sabretooth/phase_1/core/roar_intro.ogg")
@export_group("Đổi pha và kết liễu")
@export var ash_wave_shader: Shader
@export_range(0.1, 4.0, 0.05) var heat_wave_duration: float = 1.65
@export_range(0.1, 4.0, 0.05) var collapse_wave_duration: float = 1.40
@export_range(0.0, 12.0, 0.1) var collapse_flash_energy: float = 7.5
@export_range(0.0, 1.0, 0.05) var collapse_trauma: float = 0.55

var _tiger: FireSabretooth
var _animator: AnimationPlayer
var _animator_mode: Node.ProcessMode
var _combat_start: Vector3
var _door_left: Node3D
var _door_right: Node3D
var _broken_parts: Array[Node3D] = []
var _left_home: Transform3D
var _right_home: Transform3D
var _flames: Array[Node3D] = []
var _lamps: Array[OmniLight3D] = []
var _rise: Array[CPUParticles3D] = []
var _led: ShaderMaterial
var _impact_sparks: CPUParticles3D
var _impact_dust: CPUParticles3D
var _landing_dust: CPUParticles3D
var _flash: OmniLight3D
var _cage_lamp: OmniLight3D
var _audio: AudioStreamPlayer3D
var _arena_audio: FireArenaAudio
var _intro_tween: Tween
var _lighting_tween: Tween
var _jump_started: bool = false
var _phase_surge_started: bool = false
var _slag_glow: Array[StandardMaterial3D] = []
var _lava_basin: ShaderMaterial
var _lava_cascades: Array[ShaderMaterial] = []
var _ambient_embers: Array[CPUParticles3D] = []
var _collapse_sparks: CPUParticles3D
var _collapse_dust: CPUParticles3D
var _impact_flash: OmniLight3D
var _ash_wave: MeshInstance3D
var _ash_material: ShaderMaterial
var _flash_card: MeshInstance3D
var _flash_material: ShaderMaterial
var _heat_draw: OmniLight3D
var _heated: float = 0.0

@onready var _fight: BossFight = $"../TigerFight"
@onready var _intro: CameraCutscene = $"../TigerIntro"
@onready var _doors: Node3D = $"../Architecture/CageDoor"
@onready var _model: Node3D = $"../Architecture/ArenaModel"
@onready var _skylight: DirectionalLight3D = $"../FireLighting/Skylight"
@onready var _lava_rim: DirectionalLight3D = $"../FireLighting/LavaRim"
@onready var _exit_light: OmniLight3D = $ExitBeacon
@onready var _exit_reveal: FlagReveal = $"../ExitReveal"


func _ready() -> void:
	_tiger = _fight.boss as FireSabretooth
	_door_left = _doors.find_child("CageLeafLeft", true, false) as Node3D
	_door_right = _doors.find_child("CageLeafRight", true, false) as Node3D
	_broken_parts.assign([_doors.find_child("BrokenIronDoor", true, false), _doors.find_child("BrokenDoorRivets", true, false)])
	_left_home = _door_left.transform
	_right_home = _door_right.transform
	var first_visit: bool = _tiger != null and _intro.is_pending()
	_set_doors_closed(first_visit)
	_build_vfx()
	_fight.started.connect(_on_fight_started)
	_intro.started.connect(_on_intro_started)
	_intro.shot_reached.connect(_on_shot_reached)
	_intro.finished.connect(_on_intro_finished)
	if first_visit:
		_combat_start = _tiger.position
		_tiger.position = cage_wait_position - _fight.position
		_tiger.reset_physics_interpolation()
		_tiger.face_instantly(Vector3.BACK)
	else:
		for index: int in _flames.size():
			_set_brazier(idle_flame_power, index)
	if _fight.is_defeated:
		_set_cool_room()
	# Đèn cổng ra sáng theo cổng (nhặt sách thưởng mới mở), không theo lúc hổ chết
	if _exit_reveal.is_revealed():
		_exit_light.light_energy = 2.8
	else:
		_exit_reveal.revealed.connect(_light_exit, CONNECT_ONE_SHOT)
	if _arena_audio != null:
		_arena_audio.bind_gate($"../EntryGate")
		if _fight.is_defeated:
			_arena_audio.set_heat_level(-0.7, 0.0)


func _on_intro_started() -> void:
	if is_instance_valid(_tiger):
		_tiger.start_boss_music(0)
	_lighting_tween = create_tween().set_parallel(true)
	for index: int in _flames.size():
		var delay: float = index * flame_spacing
		_lighting_tween.tween_method(_swell_flame.bind(index), 0.0, 1.0, 0.64).set_delay(delay)
		if _arena_audio != null:
			_lighting_tween.tween_callback(_arena_audio.play_brazier_ignite.bind(BRAZIER_POINTS[index], 0.05)).set_delay(delay)
	_lighting_tween.tween_method(_set_led, 0.13, 1.1, 1.05)
	_lighting_tween.tween_property(_cage_lamp, ^"light_energy", 2.6, 0.94).set_delay(0.35)


func _on_shot_reached() -> void:
	if not is_instance_valid(_tiger):
		return
	if _tiger.boss_title != null:
		BossTitleOverlay.present(self, _tiger.boss_title)
	_animator = _tiger.animation_player()
	_animator_mode = _animator.process_mode
	# Cho rig chạy riêng để hitbox và các state săn vẫn ngủ trước khi trả điều khiển.
	_animator.process_mode = Node.PROCESS_MODE_ALWAYS
	_tiger.motion.play(intro_roar_clip, 0.11)
	_play_sound(cage_rattle_sound, cage_mouth_position, -0.5)
	if _arena_audio != null:
		_arena_audio.play_one_shot_at(intro_roar_sound, _tiger.global_position, 1.0)
	_intro_tween = create_tween()
	_intro_tween.tween_method(_rattle, 0.0, 1.0, warning_time)
	_intro_tween.tween_callback(_begin_jump)
	_intro_tween.tween_method(_move_tiger, 0.0, 1.0, jump_duration)
	_intro_tween.tween_callback(_land)


func _on_intro_finished() -> void:
	if _intro_tween and _intro_tween.is_running():
		_intro_tween.kill()
	if is_instance_valid(_animator):
		_animator.speed_scale = 1.0
		_animator.process_mode = _animator_mode
	if is_instance_valid(_tiger):
		_tiger.position = _combat_start
		_tiger.reset_physics_interpolation()
	_intro.camera.h_offset = 0.0
	_intro.camera.v_offset = 0.0
	_set_doors_closed(false)
	create_tween().tween_property(_cage_lamp, ^"light_energy", 0.42, 0.46)


func _on_fight_started(boss: Node3D) -> void:
	var tiger: FireSabretooth = boss as FireSabretooth
	if tiger != null:
		tiger.start_boss_music()
		tiger.phase.framing.shot_reached.connect(_start_phase_surge, CONNECT_ONE_SHOT)
		tiger.phase.finished.connect(_on_phase_changed.bind(tiger), CONNECT_ONE_SHOT)
		tiger.death_impact.connect(_on_death_impact, CONNECT_ONE_SHOT)
		tiger.state_machine.state_changed.connect(_on_boss_state_changed)
	_set_heat(fight_flame_power, 0.8)


func _on_phase_changed(tiger: FireSabretooth) -> void:
	if tiger.phase.is_in_phase_two:
		_start_phase_surge()


func _start_phase_surge() -> void:
	if _phase_surge_started:
		return
	_phase_surge_started = true
	var rise: Tween = _begin_lighting_cue()
	rise.tween_method(_set_led, float(_led.get_shader_parameter(&"power")), 1.46, 0.66)
	for index: int in _slag_glow.size():
		var glow: StandardMaterial3D = _slag_glow[index]
		rise.tween_property(glow, ^"emission_energy_multiplier", 1.65, 0.54).set_delay(0.12 + index * 0.12)
	rise.tween_method(_set_lava_heat, _heated, 1.0, heat_wave_duration * 0.70).set_delay(0.25)
	rise.tween_property(_skylight, ^"light_energy", 0.33, heat_wave_duration * 0.76)
	rise.tween_property(_lava_rim, ^"light_energy", 0.62, heat_wave_duration * 0.76)
	if _arena_audio != null:
		_arena_audio.set_heat_level(1.0, heat_wave_duration)
	# Hai góc gần chuồng sáng trước để luồng nhiệt chạy cùng hướng hổ nhìn.
	for step: int in BRAZIER_POINTS.size():
		var index: int = (step + 2) % BRAZIER_POINTS.size()
		var delay: float = heat_wave_duration * (0.24 + step * 0.16)
		rise.tween_method(_set_brazier.bind(index), _lamps[index].light_energy, phase_two_flame_power, 0.42).set_delay(delay)
		rise.tween_callback(_enable_embers.bind(index)).set_delay(delay)


func _on_boss_state_changed(_from: StringName, next: StringName) -> void:
	if next == &"TigerTransformation":
		_set_heat(idle_flame_power * 0.55, 0.32)
	elif next == &"TigerTrueDeath":
		_draw_heat_to_tiger()


func _draw_heat_to_tiger() -> void:
	if _arena_audio != null:
		_arena_audio.set_heat_level(-0.7, 0.85)
	var gather: Tween = _begin_lighting_cue()
	var point: Vector3 = _on_floor(_tiger.global_position)
	_heat_draw.global_position = point + Vector3.UP * 0.58
	var reach: float = _blast_reach(point)
	for index: int in _flames.size():
		var delay: float = (1.0 - _ground_distance(_flames[index].global_position, point) / reach) * 0.52
		gather.tween_method(_set_brazier.bind(index), _lamps[index].light_energy, 0.0, 0.44).set_delay(delay)
		_ambient_embers[index].emitting = false
	for glow: StandardMaterial3D in _slag_glow:
		gather.tween_property(glow, ^"emission_energy_multiplier", 0.12, 0.55)
	gather.tween_method(_set_lava_heat, _heated, -0.62, 0.86)
	gather.tween_property(_lava_rim, ^"light_energy", 0.13, 0.84)
	gather.tween_property(_skylight, ^"light_energy", 0.27, 0.84)
	gather.tween_method(_set_led, float(_led.get_shader_parameter(&"power")), 0.12, 0.68)
	gather.tween_property(_heat_draw, ^"light_energy", 2.0, 0.66).set_delay(0.20)


func _on_death_impact(world_position: Vector3) -> void:
	var point: Vector3 = _on_floor(world_position)
	var reach: float = _blast_reach(point)
	var impact: Tween = _begin_lighting_cue()
	_set_cool_room()
	_heat_draw.light_energy = 0.0
	_impact_flash.light_energy = collapse_flash_energy
	_collapse_sparks.global_position = point + Vector3.UP * 0.58
	_collapse_dust.global_position = point + Vector3.UP * 0.40
	_collapse_sparks.restart()
	_collapse_dust.restart()
	_ash_wave.global_position = point + Vector3.UP * 0.10
	var local_point: Vector3 = to_local(point)
	_ash_material.set_shader_parameter(&"blast_center", Vector2(local_point.x, local_point.z))
	var flash_point: Vector3 = point + Vector3.UP * 1.20
	var camera: Camera3D = get_viewport().get_camera_3d()
	if camera != null:
		var near_side: Vector3 = (camera.global_position - point).slide(Vector3.UP).normalized()
		flash_point += near_side * 2.10
		_flash_card.global_basis = camera.global_basis.orthonormalized()
		if camera == _tiger.death_framing.camera:
			impact.tween_method(_shake_camera.bind(camera, collapse_trauma), 1.0, 0.0, BURST_FLASH_TIME)
		else:
			ScreenShake.add_trauma(collapse_trauma)
	_flash_card.global_position = flash_point
	_impact_flash.global_position = flash_point
	_expand_ash(0.0, reach)
	_fade_flash(0.0)
	_ash_wave.show()
	_flash_card.show()
	impact.tween_method(_fade_flash, 0.0, 1.0, BURST_FLASH_TIME)
	impact.tween_method(_expand_ash.bind(reach), 0.0, 1.0, collapse_wave_duration).set_delay(0.10)
	for index: int in _flames.size():
		var fraction: float = _ground_distance(_flames[index].global_position, point) / reach
		# Mặt tro nở nhanh ở tâm rồi chậm dần khi tới thành.
		var arrival: float = clampf(1.0 - pow(1.0 - clampf(fraction / 0.78, 0.0, 1.0), 1.0 / 1.65), 0.12, 0.91)
		impact.tween_method(_flare_brazier.bind(index), 0.0, 1.0, 0.48).set_delay(0.10 + collapse_wave_duration * arrival)
	impact.chain().tween_callback(_ash_wave.hide)


func _on_floor(point: Vector3) -> Vector3:
	var local_point: Vector3 = to_local(point)
	local_point.y = FLOOR_HEIGHT
	return to_global(local_point)


func _ground_distance(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


func _blast_reach(point: Vector3) -> float:
	var reach: float = 0.0
	for flame: Node3D in _flames:
		reach = maxf(reach, _ground_distance(flame.global_position, point))
	return reach + 4.0


func _expand_ash(progress: float, reach: float) -> void:
	var extent: float = lerpf(2.0, reach, 1.0 - pow(1.0 - progress, 1.65))
	_ash_wave.scale = Vector3.ONE * extent
	_ash_material.set_shader_parameter(&"extent", extent)
	_ash_material.set_shader_parameter(&"progress", progress)


func _fade_flash(progress: float) -> void:
	_flash_card.scale = Vector3.ONE * lerpf(0.75, 2.35, progress)
	_flash_material.set_shader_parameter(&"progress", progress)
	_impact_flash.light_energy = collapse_flash_energy * pow(1.0 - progress, 3.0)
	if progress >= 1.0:
		_flash_card.hide()


func _flare_brazier(progress: float, index: int) -> void:
	var flare: float = pow(maxf(sin(progress * PI), 0.0), 1.5)
	_set_brazier(idle_flame_power * 0.38 + phase_two_flame_power * 0.88 * flare, index)


func _enable_embers(index: int) -> void:
	_ambient_embers[index].emitting = true


func _set_cool_room() -> void:
	_set_lava_heat(-0.62)
	_set_led(0.12)
	_skylight.light_energy = 0.29
	_lava_rim.light_energy = 0.13
	for glow: StandardMaterial3D in _slag_glow:
		glow.emission_energy_multiplier = 0.12
	for index: int in _flames.size():
		_set_brazier(idle_flame_power * 0.38, index)
		_ambient_embers[index].emitting = false


func _light_exit() -> void:
	create_tween().tween_property(_exit_light, ^"light_energy", 2.8, 0.52)


func _build_vfx() -> void:
	var flame_material: ShaderMaterial = ShaderMaterial.new()
	flame_material.shader = HEAT_SHADER
	var flame_mesh: QuadMesh = QuadMesh.new()
	flame_mesh.size = Vector2(1.92, 3.15)
	flame_mesh.material = flame_material
	var spark_material: StandardMaterial3D = StandardMaterial3D.new()
	spark_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	spark_material.vertex_color_use_as_albedo = true
	spark_material.emission_enabled = true
	spark_material.emission = Color(1.0, 0.18, 0.012)
	spark_material.emission_energy_multiplier = 1.25
	var spark_mesh: BoxMesh = BoxMesh.new()
	spark_mesh.size = Vector3(0.032, 0.12, 0.032)
	spark_mesh.material = spark_material
	for point: Vector3 in BRAZIER_POINTS:
		var flame: Node3D = Node3D.new()
		flame.position = point
		add_child(flame)
		for card: int in 2:
			var leaf: MeshInstance3D = MeshInstance3D.new()
			leaf.mesh = flame_mesh
			leaf.position.y = flame_mesh.size.y * 0.5 - 0.04
			leaf.rotation.y = 0.38 + card * PI * 0.5
			leaf.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			flame.add_child(leaf)
		flame.hide()
		_flames.append(flame)
		_lamps.append(_make_light(point + Vector3.UP * 1.22, Color(1.0, 0.47, 0.19), 9.7))
		var embers: CPUParticles3D = _make_particles(spark_mesh, point, 15, 1.55, Vector3.UP, 23.0, Vector2(0.4, 1.95), Vector3(0.38, 0.1, 0.38))
		embers.one_shot = false
		embers.explosiveness = 0.0
		embers.gravity = Vector3(0.16, 0.56, 0.06)
		_rise.append(embers)
		# Rải thêm vài hạt vào phía trong, giữ khoảng trống quanh vùng báo đòn.
		var inward: Vector3 = Vector3(-point.x, 0.0, -point.z).normalized()
		var air: CPUParticles3D = _make_particles(spark_mesh, point + inward * 1.8, 5, 2.8, Vector3.UP + inward * 0.66, 21.0, Vector2(0.65, 1.36), Vector3(1.5, 0.18, 1.5))
		air.one_shot = false
		air.explosiveness = 0.0
		air.gravity = Vector3.UP * 0.16
		air.scale_amount_min = 0.75
		air.scale_amount_max = 1.65
		air.color_ramp = _dust_gradient(Color(1.0, 0.36, 0.10, 0.93))
		_ambient_embers.append(air)

	_led = ShaderMaterial.new()
	_led.shader = HEAT_SHADER
	_led.set_shader_parameter(&"heated_iron", true)
	_set_led(0.13)
	var led_mesh: QuadMesh = QuadMesh.new()
	led_mesh.size = Vector2(0.135, 1.14)
	led_mesh.material = _led
	for side: float in [-1.0, 1.0]:
		for mark: float in [1.96, 3.80]:
			var slit: MeshInstance3D = MeshInstance3D.new()
			slit.mesh = led_mesh
			slit.position = Vector3(side * 5.53, mark, -18.25)
			slit.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(slit)
	_cage_lamp = _make_light(Vector3(-2.9, 5.1, -17.25), Color(1.0, 0.57, 0.33), 10.0)
	_flash = _make_light(cage_mouth_position + Vector3(0, 0.38, 1.45), Color(1.0, 0.32, 0.075), 8.8)

	var smoke: StandardMaterial3D = StandardMaterial3D.new()
	smoke.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	smoke.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	smoke.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	smoke.vertex_color_use_as_albedo = true
	smoke.albedo_texture = DUST_TEXTURE
	var dust_mesh: QuadMesh = QuadMesh.new()
	dust_mesh.material = smoke
	dust_mesh.size = Vector2(2.6, 2.6)
	_impact_sparks = _make_particles(spark_mesh, cage_mouth_position, 66, 0.61, Vector3(0, 0.26, 1), 62.0, Vector2(4.2, 15.1), Vector3(2.31, 1.12, 0.12))
	_impact_sparks.gravity = Vector3.DOWN * 12.0
	_impact_dust = _make_particles(dust_mesh, cage_mouth_position - Vector3.UP * 1.24, 22, 1.33, Vector3(0, 0.28, 1), 87.0, Vector2(0.7, 5.4), Vector3(1.58, 0.36, 0.22))
	_impact_dust.color_ramp = _dust_gradient(Color(0.46, 0.27, 0.23, 0.73))
	_landing_dust = _make_particles(dust_mesh, Vector3.ZERO, 22, 1.08, Vector3.UP, 86.0, Vector2(1.72, 4.6), Vector3(0.92, 0.16, 1.3))
	_landing_dust.color_ramp = _dust_gradient(Color(0.37, 0.29, 0.29, 0.51))
	_audio = AudioStreamPlayer3D.new()
	_audio.bus = &"SFX"
	_audio.unit_size = 28.0
	_audio.max_distance = 85.0
	_audio.attenuation_filter_cutoff_hz = 20500.0
	_audio.attenuation_filter_db = 0.0
	add_child(_audio)
	_arena_audio = FireArenaAudio.new()
	_arena_audio.name = &"FireArenaAudio"
	_arena_audio.include_lava_cascade = true
	_arena_audio.initial_heat = 0.25
	add_child(_arena_audio)
	_build_collapse_vfx(spark_mesh, dust_mesh)
	_build_lava_materials()


func _build_collapse_vfx(spark_mesh: BoxMesh, dust_mesh: Mesh) -> void:
	_impact_flash = _make_light(Vector3.ZERO, Color(1.0, 0.61, 0.27), 12.0)
	_heat_draw = _make_light(Vector3.ZERO, Color(1.0, 0.19, 0.035), 5.2)
	var flyaway_coal: BoxMesh = BoxMesh.new()
	flyaway_coal.size = Vector3(0.027, 0.068, 0.025)
	flyaway_coal.material = spark_mesh.material
	_collapse_sparks = _make_particles(flyaway_coal, Vector3.ZERO, 32, 0.92, Vector3.UP, 84.0, Vector2(6.0, 14.5), Vector3(0.94, 0.18, 0.75))
	_collapse_sparks.gravity = Vector3.DOWN * 13.0
	_collapse_sparks.scale_amount_min = 0.72
	_collapse_sparks.scale_amount_max = 2.35
	_collapse_sparks.color_ramp = _dust_gradient(Color(1.0, 0.48, 0.15))
	_collapse_dust = _make_particles(dust_mesh, Vector3.ZERO, 22, 1.37, Vector3.UP, 88.0, Vector2(2.0, 5.7), Vector3(1.35, 0.08, 0.88))
	_collapse_dust.gravity = Vector3.UP * 0.08
	_collapse_dust.color_ramp = _dust_gradient(Color(0.43, 0.34, 0.30, 0.55))
	_ash_material = ShaderMaterial.new()
	_ash_material.shader = ash_wave_shader
	_flash_material = ShaderMaterial.new()
	_flash_material.shader = ash_wave_shader
	_flash_material.set_shader_parameter(&"flash", true)
	_ash_wave = _make_card(_ash_material)
	_ash_wave.rotation.x = -PI * 0.5
	_flash_card = _make_card(_flash_material)


func _make_card(material: ShaderMaterial) -> MeshInstance3D:
	var quad: QuadMesh = QuadMesh.new()
	quad.size = Vector2(2.0, 2.0)
	quad.material = material
	var card: MeshInstance3D = MeshInstance3D.new()
	card.mesh = quad
	card.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	card.hide()
	add_child(card)
	return card


func _build_lava_materials() -> void:
	# Bỏ bóng trên bề mặt phát sáng dưới vực để đèn không tốn thêm lượt vẽ.
	var basin: MeshInstance3D = _model.find_child("MagmaticBasin", true, false) as MeshInstance3D
	var source: StandardMaterial3D = basin.get_active_material(0) as StandardMaterial3D
	_lava_basin = ShaderMaterial.new()
	_lava_basin.shader = MAGMA_SHADER
	_lava_basin.set_shader_parameter(&"magma_pattern", source.albedo_texture)
	_lava_basin.set_shader_parameter(&"drift", BASIN_FLOW)
	basin.material_override = _lava_basin
	basin.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for step: int in range(1, 4):
		var cascade: MeshInstance3D = _model.find_child("LavaCascade%d" % step, true, false) as MeshInstance3D
		var molten: ShaderMaterial = _lava_basin.duplicate() as ShaderMaterial
		molten.set_shader_parameter(&"drift", CASCADE_FLOW)
		cascade.material_override = molten
		cascade.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_lava_cascades.append(molten)
		var gouge: MeshInstance3D = _model.find_child("GougeEmber%d" % step, true, false) as MeshInstance3D
		var glow: StandardMaterial3D = gouge.get_active_material(0).duplicate() as StandardMaterial3D
		glow.emission_enabled = true
		glow.emission = Color(1.0, 0.18, 0.018)
		glow.emission_energy_multiplier = 0.18
		gouge.material_override = glow
		_slag_glow.append(glow)


func _set_lava_heat(heat: float) -> void:
	_heated = heat
	_paint_magma(_lava_basin, heat * 0.62)
	for index: int in _lava_cascades.size():
		var cascade_heat: float = heat
		if heat > 0.0:
			var stagger: float = float(index) * 0.16
			cascade_heat = smoothstep(stagger, stagger + 0.68, heat)
		_paint_magma(_lava_cascades[index], cascade_heat)


func _paint_magma(material: ShaderMaterial, heat: float) -> void:
	var mid: Color = Color(0.75, 0.145, 0.026)
	var peak: Color = Color(1.0, 0.41, 0.092)
	if heat >= 0.0:
		mid = mid.lerp(Color(1.28, 0.32, 0.044), heat)
		peak = peak.lerp(Color(1.65, 0.71, 0.15), heat)
	else:
		mid = mid.lerp(Color(0.30, 0.042, 0.018), -heat)
		peak = peak.lerp(Color(0.59, 0.14, 0.035), -heat)
	material.set_shader_parameter(&"flowing", mid)
	material.set_shader_parameter(&"hottest", peak)


func _make_light(point: Vector3, tint: Color, radius: float) -> OmniLight3D:
	var lamp: OmniLight3D = OmniLight3D.new()
	lamp.position = point
	lamp.light_color = tint
	lamp.light_energy = 0.0
	lamp.omni_range = radius
	lamp.omni_attenuation = 1.27
	lamp.shadow_enabled = false
	add_child(lamp)
	return lamp


func _make_particles(mesh: Mesh, point: Vector3, count: int, life: float, heading: Vector3, spread: float, speed: Vector2, bounds: Vector3) -> CPUParticles3D:
	var fx: CPUParticles3D = CPUParticles3D.new()
	fx.emitting = false
	fx.one_shot = true
	fx.explosiveness = 0.94
	fx.amount = count
	fx.lifetime = life
	fx.lifetime_randomness = 0.34
	fx.mesh = mesh
	fx.position = point
	fx.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	fx.emission_box_extents = bounds
	fx.direction = heading.normalized()
	fx.spread = spread
	fx.initial_velocity_min = speed.x
	fx.initial_velocity_max = speed.y
	fx.gravity = Vector3.UP * 0.28
	fx.scale_amount_min = 0.34
	fx.scale_amount_max = 1.12
	fx.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(fx)
	return fx


func _dust_gradient(middle: Color) -> Gradient:
	var ramp: Gradient = Gradient.new()
	ramp.offsets = PackedFloat32Array([0.0, 0.16, 0.49, 1.0])
	ramp.colors = PackedColorArray([Color(middle, 0.0), middle, Color(middle, middle.a * 0.56), Color(middle, 0.0)])
	return ramp


func _swell_flame(progress: float, index: int) -> void:
	var rise: float = smoothstep(0.0, 0.36, progress)
	var flare: float = 1.0 + 0.36 * (1.0 - smoothstep(0.33, 1.0, progress))
	_set_brazier(fight_flame_power * rise * flare, index)


func _set_brazier(power: float, index: int) -> void:
	var flame: Node3D = _flames[index]
	var on: bool = power > 0.03
	flame.visible = on
	flame.scale = Vector3(0.89, clampf(power * 0.42, 0.19, 1.35), 0.89)
	_lamps[index].light_energy = power
	if on and not _rise[index].emitting:
		_rise[index].emitting = true
	elif not on:
		_rise[index].emitting = false


func _set_led(power: float) -> void:
	_led.set_shader_parameter(&"power", power)


func _set_heat(power: float, led_power: float) -> void:
	var cue: Tween = _begin_lighting_cue()
	for index: int in _flames.size():
		cue.tween_method(_set_brazier.bind(index), _lamps[index].light_energy, power, 0.7)
	cue.tween_method(_set_led, float(_led.get_shader_parameter(&"power")), led_power, 0.7)


func _begin_lighting_cue() -> Tween:
	if _lighting_tween:
		_lighting_tween.kill()
	_lighting_tween = create_tween().set_parallel(true).set_ignore_time_scale()
	return _lighting_tween


func _set_doors_closed(closed: bool) -> void:
	_door_left.visible = closed
	_door_right.visible = closed
	for piece: Node3D in _broken_parts:
		piece.visible = not closed


func _rattle(progress: float) -> void:
	var shiver: float = sin(progress * 48.0) * progress * progress
	_door_left.position = _left_home.origin + Vector3(shiver * 0.058, 0.0, shiver * 0.134)
	_door_right.position = _right_home.origin - Vector3(shiver * 0.047, 0.0, shiver * 0.11)
	_door_left.rotation.z = shiver * 0.036
	_door_right.rotation.z = shiver * 0.027


func _begin_jump() -> void:
	_jump_started = false
	var length: float = _tiger.motion.play(intro_pounce_clip, 0.075)
	_animator.speed_scale = length / jump_duration


func _move_tiger(progress: float) -> void:
	var arrive: float = smoothstep(0.0, 1.0, progress)
	var start: Vector3 = cage_wait_position - _fight.position
	_tiger.position = start.lerp(_combat_start, arrive)
	_tiger.position.y += sin(progress * PI) * jump_height
	if arrive >= 0.35 and not _jump_started:
		_jump_started = true
		_break_cage()


func _break_cage() -> void:
	_impact_sparks.restart()
	_impact_dust.restart()
	_play_sound(cage_hit_sound, cage_mouth_position)
	_flash.light_energy = 5.4
	create_tween().tween_property(_flash, ^"light_energy", 0.0, 0.34).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	create_tween().tween_method(_shake_shot, 1.0, 0.0, 0.38)
	var scatter: Tween = create_tween().set_parallel(true)
	scatter.tween_property(_door_left, ^"position", _left_home.origin + Vector3(-4.7, -1.7, 2.71), 0.61).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	scatter.tween_property(_door_right, ^"position", _right_home.origin + Vector3(4.6, -1.6, 2.16), 0.61).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	scatter.tween_property(_door_left, ^"rotation", Vector3(1.19, -0.54, -0.75), 0.61)
	scatter.tween_property(_door_right, ^"rotation", Vector3(1.12, 0.64, 0.53), 0.61)
	scatter.chain().tween_callback(_set_doors_closed.bind(false))


func _land() -> void:
	_landing_dust.global_position = _tiger.global_position + Vector3.UP * 0.33
	_landing_dust.restart()
	_play_sound(landing_sound, _tiger.global_position, 1.0)
	if _arena_audio != null:
		_arena_audio.play_one_shot_at(intro_roar_sound, _tiger.global_position, 1.5)
	_animator.speed_scale = 1.0
	_tiger.motion.play(intro_roar_clip, 0.13)
	create_tween().tween_method(_shake_shot, 0.64, 0.0, 0.31)


func _shake_shot(weight: float) -> void:
	_shake_camera(weight, _intro.camera, cage_trauma)


func _shake_camera(weight: float, camera: Camera3D, trauma: float) -> void:
	var gain: float = weight * trauma * ScreenShake.strength
	var phase: float = weight * 48.0
	camera.h_offset = sin(phase) * gain * 0.30
	camera.v_offset = cos(phase * 1.44) * gain * 0.23


func _play_sound(stream: AudioStream, point: Vector3, volume_db: float = 0.0) -> void:
	if stream != null:
		_audio.global_position = point
		_audio.stream = stream
		_audio.volume_db = volume_db
		_audio.play()

