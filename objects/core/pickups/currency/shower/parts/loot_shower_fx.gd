class_name LootShowerFx
extends Node3D
## Phần ánh sáng của mưa tiền: nén sáng quanh xác, chớp nổ, vòng sóng, cột sáng, quầng lớn dần quanh người chơi.
## Dùng mặt phẳng phát sáng thay cho đèn thật (đèn thật làm giật lúc bật lần đầu). Các mảnh dùng lại cho cả lúc nổ lẫn lúc kết.

const STRENGTH := &"strength"
const PROGRESS := &"progress"
const TINT := &"tint"
const RING_LIFT: float = 0.06
## Kéo mảnh sáng về phía camera cho khỏi chìm trong xác boss; phối cảnh gần như không đổi
const FRONT: float = 5.0

@export_range(0.0, 10.0, 0.05, "suffix:m") var body_height: float = 1.5
@export_range(0.0, 20.0, 0.1, "suffix:m") var charge_size: float = 9.0
@export_range(0.0, 30.0, 0.1, "suffix:m") var flash_size: float = 15.0
@export_range(0.0, 30.0, 0.1, "suffix:m") var rays_size: float = 21.0
@export_range(0.05, 3.0, 0.01, "suffix:s") var burst_time: float = 0.5
@export var aura_size: Vector2 = Vector2(3.5, 8.0)
@export_range(0.05, 3.0, 0.01, "suffix:s") var finale_time: float = 0.75

var _data: LootShowerData
var _aura_level: float = 0.0
var _aura_kick: float = 0.0
var _aura_shown: float = 0.0
var _flash_at_chest: bool = false
var _tweens: Dictionary[MeshInstance3D, Tween] = {}
var _sizes: Dictionary[MeshInstance3D, float] = {}

@onready var _flash: MeshInstance3D = $Flash
@onready var _rays: MeshInstance3D = $Rays
@onready var _ring: MeshInstance3D = $Ring
@onready var _beam: MeshInstance3D = $Beam
@onready var _aura: MeshInstance3D = $Aura
@onready var _sparks_in: CPUParticles3D = $SparksIn
@onready var _sparks_out: CPUParticles3D = $SparksOut


func setup(data: LootShowerData, color: Color) -> void:
	_data = data
	for part: MeshInstance3D in [_flash, _rays, _ring, _beam, _aura]:
		part.hide()
		_material(part).set_shader_parameter(TINT, color)


func charge(origin: Vector3, time: float) -> void:
	_sparks_in.lifetime = maxf(time * 0.8, 0.05)
	_sparks_in.global_position = origin + Vector3.UP * body_height
	_sparks_in.restart()
	_flash_at_chest = false
	# Quầng co lại và gắt dần: năng lượng bị ép vào trong
	_play(_flash, time, charge_size, charge_size * 0.35, 0.0, 0.95, Tween.EASE_IN)


func burst(origin: Vector3) -> void:
	_flash_at_chest = false
	_play(_flash, burst_time * 0.7, flash_size * 0.6, flash_size, 1.0, 0.0, Tween.EASE_OUT)
	_play(_rays, burst_time, rays_size * 0.45, rays_size, 1.0, 0.0, Tween.EASE_OUT)
	_wave(origin, _data.burst_ring, burst_time)
	_spray(origin + Vector3.UP * body_height, 1.0)
	if _data.beam_height > 0.0:
		_beam.global_position = origin
		_play(_beam, _beam_time(), 1.0, 0.35, 0.95, 0.0, Tween.EASE_IN)


## Một viên vừa về: quầng quanh người chơi giật lên và lớn dần
func feed(progress: float) -> void:
	_aura_level = lerpf(0.25, 0.8, progress)
	_aura_kick = 1.0


func finale(feet: Vector3) -> void:
	_flash_at_chest = true
	_aura_level = 0.0
	_aura_kick = 1.0
	_play(_flash, finale_time * 0.7, flash_size * 0.35, flash_size * 0.7, 0.9, 0.0, Tween.EASE_OUT)
	_play(_rays, finale_time, rays_size * 0.3, rays_size * 0.7, 1.0, 0.0, Tween.EASE_OUT)
	_wave(feet, _data.finale_ring, finale_time)
	_spray(feet + Vector3.UP * _data.chest_height, 0.8)


func advance(origin: Vector3, chest: Vector3) -> void:
	var camera: Camera3D = get_viewport().get_camera_3d()
	if camera == null:
		return
	var view: Basis = camera.global_basis
	var focus: Vector3 = chest if _flash_at_chest else origin + Vector3.UP * body_height
	# Kéo dọc theo tia nhìn và thu nhỏ theo khoảng cách: trên màn hình vẫn đúng tâm, đúng cỡ dù boss ở rìa khung hình
	var pull: float = clampf(FRONT / maxf(focus.distance_to(camera.global_position), 0.01), 0.0, 0.9)
	var at: Vector3 = focus.lerp(camera.global_position, pull)
	_face(_flash, at, view, 1.0 - pull)
	_face(_rays, at, view, 1.0 - pull)
	if _beam.visible:
		# Chỉ quay quanh trục đứng: cột luôn thẳng lên trời
		var flat := Vector3(view.z.x, 0.0, view.z.z).normalized()
		var width: float = _sizes[_beam] * _data.beam_height * 0.22
		_beam.global_transform = Transform3D(Basis(Vector3.UP.cross(flat) * width, Vector3.UP * _data.beam_height, flat), origin + Vector3.UP * _data.beam_height * 0.5)
	var delta: float = get_process_delta_time()
	_aura_kick = move_toward(_aura_kick, 0.0, delta * 7.0)
	var shown: float = _aura_level + _aura_kick * 0.35
	_aura_shown = move_toward(_aura_shown, shown, delta * 9.0)
	_aura.visible = _aura_shown > 0.01
	if _aura.visible:
		_material(_aura).set_shader_parameter(STRENGTH, _aura_shown)
		_sizes[_aura] = lerpf(aura_size.x, aura_size.y, _aura_shown)
		# Trải trên sàn dưới chân: dựng đứng thì bị sàn cắt ngang thành một vệt thẳng
		var size: float = _sizes[_aura]
		var feet: Vector3 = chest + Vector3.DOWN * (_data.chest_height - RING_LIFT)
		_aura.global_transform = Transform3D(Basis(Vector3.RIGHT * size, Vector3.FORWARD * size, Vector3.UP * size), feet)


func _face(part: MeshInstance3D, at: Vector3, view: Basis, ratio: float) -> void:
	if not part.visible:
		return
	var size: float = _sizes[part] * ratio
	part.global_transform = Transform3D(Basis(view.x * size, view.y * size, view.z * size), at)


func _wave(center: Vector3, size: float, time: float) -> void:
	if size <= 0.0:
		return
	_ring.global_position = center + Vector3.UP * RING_LIFT
	var tween: Tween = _play(_ring, time, size * 0.12, size, 1.0, 0.0, Tween.EASE_OUT)
	var material: ShaderMaterial = _material(_ring)
	tween.tween_method(func(value: float) -> void: material.set_shader_parameter(PROGRESS, value), 0.0, 1.0, time)
	tween.tween_method(func(value: float) -> void: _ring.scale = Vector3(value, 1.0, value), size * 0.12, size, time)


func _spray(at: Vector3, power: float) -> void:
	_sparks_out.speed_scale = power
	_sparks_out.global_position = at
	_sparks_out.restart()


func _play(part: MeshInstance3D, time: float, from_size: float, to_size: float, from_strength: float, to_strength: float, ease_type: Tween.EaseType) -> Tween:
	if _tweens.has(part) and _tweens[part].is_valid():
		_tweens[part].kill()
	var material: ShaderMaterial = _material(part)
	_sizes[part] = from_size
	material.set_shader_parameter(STRENGTH, from_strength)
	part.show()
	var span: float = maxf(time, 0.01)
	var tween: Tween = create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(ease_type)
	tween.tween_method(func(value: float) -> void: _sizes[part] = value, from_size, to_size, span)
	tween.tween_method(func(value: float) -> void: material.set_shader_parameter(STRENGTH, value), from_strength, to_strength, span).set_trans(Tween.TRANS_QUAD)
	tween.finished.connect(func() -> void: part.visible = to_strength > 0.0)
	_tweens[part] = tween
	return tween


## Cột sáng ở lại suốt lúc mưa rơi
func _beam_time() -> float:
	return _data.spray_time + _data.flight_time.y + _data.bounce_time


func _material(part: MeshInstance3D) -> ShaderMaterial:
	return part.material_override as ShaderMaterial
