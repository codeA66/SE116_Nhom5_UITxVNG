class_name AshwingRoarWaveVfx
extends Node3D
## Hiệu ứng sóng âm gầm nhiều lớp gồm các vòm áp suất không khí và vòng sóng mặt đất tỏa ra từ Rồng Ashwing.

const SHADER := preload("res://entities/bosses/dragons/ashwing/vfx/shaders/ashwing_roar_wave.gdshader")
const WAVE_COUNT: int = 3
const WAVE_STAGGER: float = 0.24
const WAVE_DURATION: float = 1.05
const MIN_SPHERE_RADIUS: float = 0.9
const MAX_SPHERE_RADIUS: float = 15.5
const MIN_RING_SIZE: float = 2.2
const MAX_RING_SIZE: float = 24.0

var _spheres: Array[MeshInstance3D] = []
var _rings: Array[MeshInstance3D] = []
var _sphere_mats: Array[ShaderMaterial] = []
var _ring_mats: Array[ShaderMaterial] = []
var _elapsed: float = 0.0
var _total_duration: float = 0.0
var _active: bool = false


func _ready() -> void:
	_total_duration = WAVE_DURATION + WAVE_STAGGER * float(WAVE_COUNT - 1)
	var base_sphere := SphereMesh.new()
	base_sphere.radius = 1.0
	base_sphere.height = 2.0
	base_sphere.radial_segments = 24
	base_sphere.rings = 14

	var base_ring := PlaneMesh.new()
	base_ring.size = Vector2.ONE

	for i: int in WAVE_COUNT:
		var smat := ShaderMaterial.new()
		smat.shader = SHADER
		smat.set_shader_parameter(&"is_ring", 0.0)
		smat.set_shader_parameter(&"alpha_scale", 0.0)
		_sphere_mats.append(smat)

		var sphere := MeshInstance3D.new()
		sphere.name = StringName("RoarDome_%d" % i)
		sphere.mesh = base_sphere
		sphere.material_override = smat
		sphere.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		sphere.top_level = true
		sphere.visible = false
		add_child(sphere)
		_spheres.append(sphere)

		var rmat := ShaderMaterial.new()
		rmat.shader = SHADER
		rmat.set_shader_parameter(&"is_ring", 1.0)
		rmat.set_shader_parameter(&"alpha_scale", 0.0)
		_ring_mats.append(rmat)

		var ring := MeshInstance3D.new()
		ring.name = StringName("RoarRing_%d" % i)
		ring.mesh = base_ring
		ring.material_override = rmat
		ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		ring.top_level = true
		ring.visible = false
		add_child(ring)
		_rings.append(ring)

	set_process(false)


func play_at(origin: Vector3, ground_pos: Vector3) -> void:
	_elapsed = 0.0
	_active = true
	for i: int in WAVE_COUNT:
		_spheres[i].global_position = origin
		_rings[i].global_position = Vector3(ground_pos.x, ground_pos.y + 0.1, ground_pos.z)
	_apply_waves(0.0)
	set_process(true)


func stop() -> void:
	_active = false
	set_process(false)
	for i: int in WAVE_COUNT:
		if i < _spheres.size():
			_spheres[i].visible = false
			_rings[i].visible = false


func _process(delta: float) -> void:
	if not _active:
		set_process(false)
		return
	_elapsed += delta
	if _elapsed >= _total_duration:
		stop()
		return
	_apply_waves(_elapsed)


func _apply_waves(elapsed: float) -> void:
	for i: int in WAVE_COUNT:
		var local_t: float = elapsed - float(i) * WAVE_STAGGER
		if local_t < 0.0 or local_t >= WAVE_DURATION:
			_spheres[i].visible = false
			_rings[i].visible = false
			continue
		var u: float = local_t / WAVE_DURATION
		var ease_u: float = 1.0 - pow(1.0 - u, 2.4)
		var fade: float = smoothstep(0.0, 0.1, u) * (1.0 - smoothstep(0.35, 1.0, u))
		var weight: float = 1.0 - float(i) * 0.18

		var s_scale: float = lerpf(MIN_SPHERE_RADIUS, MAX_SPHERE_RADIUS, ease_u)
		_spheres[i].visible = true
		_spheres[i].scale = Vector3.ONE * s_scale
		_sphere_mats[i].set_shader_parameter(&"wave_phase", u)
		_sphere_mats[i].set_shader_parameter(&"alpha_scale", fade * 0.85 * weight)

		var r_scale: float = lerpf(MIN_RING_SIZE, MAX_RING_SIZE, ease_u)
		_rings[i].visible = true
		_rings[i].scale = Vector3(r_scale, 1.0, r_scale)
		_ring_mats[i].set_shader_parameter(&"wave_phase", u)
		_ring_mats[i].set_shader_parameter(&"alpha_scale", fade * 1.05 * weight)
