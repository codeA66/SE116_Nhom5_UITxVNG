class_name MortarShell
extends Node3D
## Cầu tuyết to của Pháo Tuyết: bay theo vòng cung cố định từ miệng pháo tới điểm rơi trong flight_time,
## vòng báo trước nằm trên đất ở điểm rơi và thu dần. Chạm đất: quét vùng nổ một lần, trúng cáo thì gây
## sát thương rồi làm chậm (FrostSlow). Dùng qua ObjectPool của quái: xong thì phát landed và tự nhả về.

signal landed(shell: MortarShell, point: Vector3)

var _from: Vector3
var _to: Vector3
var _data: MortarAttackData
var _attack: AttackData
var _source: WeakRef
var _age: float = 0.0
var _query: PhysicsShapeQueryParameters3D
var _sphere: SphereShape3D

@onready var _visual: Node3D = $Visual
@onready var _telegraph: MeshInstance3D = $Telegraph
@onready var _telegraph_mat: ShaderMaterial = _telegraph.material_override as ShaderMaterial


func _ready() -> void:
	# Một query dùng lại cho mọi lần nổ thay vì tạo mới
	_sphere = SphereShape3D.new()
	_query = PhysicsShapeQueryParameters3D.new()
	_query.shape = _sphere
	_query.collide_with_areas = false
	set_physics_process(false)


func launch(from: Vector3, to: Vector3, data: MortarAttackData, attack: AttackData, source: Node3D) -> void:
	_from = from
	_to = to
	_data = data
	_attack = attack
	_source = weakref(source)
	_age = 0.0
	global_position = from
	reset_physics_interpolation()
	_telegraph.global_position = to + Vector3.UP * 0.06
	_telegraph.reset_physics_interpolation()
	_telegraph.visible = true
	_update_telegraph(0.0)
	set_physics_process(true)


func pool_released() -> void:
	set_physics_process(false)
	if is_node_ready():
		_telegraph.visible = false


func _physics_process(delta: float) -> void:
	_age += delta
	var t := clampf(_age / maxf(_data.flight_time, 0.001), 0.0, 1.0)
	# Vòng cung parabol trên đoạn thẳng: đúng điểm rơi bất kể độ cao hai đầu
	global_position = _from.lerp(_to, t) + Vector3.UP * (4.0 * _data.arc_height * t * (1.0 - t))
	_visual.rotation.x += delta * 6.0
	_update_telegraph(t)
	if t >= 1.0:
		_explode()


func _update_telegraph(t: float) -> void:
	var size := _data.blast_radius * lerpf(_data.telegraph_start_scale, 1.0, t)
	_telegraph.scale = Vector3(size, 1.0, size)
	_telegraph_mat.set_shader_parameter(&"progress", t)


func _explode() -> void:
	set_physics_process(false)
	_sphere.radius = _data.blast_radius
	_query.collision_mask = _data.hit_mask
	_query.transform = Transform3D(Basis.IDENTITY, _to + Vector3.UP * 0.5)
	for hit: Dictionary in get_world_3d().direct_space_state.intersect_shape(_query, 8):
		var player := hit.collider as Player
		if player == null:
			continue
		var info := DamageInfo.new(_attack.damage, _attack.damage_type, Vector3.ZERO, _source.get_ref())
		info.attack = _attack
		info.set_contact(player.global_position, Vector3.DOWN)
		if player.receive_environment_hit(info):
			FrostSlow.apply(player, _data.slow_factor, _data.slow_duration)
	CombatFx.spawn_death(_to + Vector3.UP * 0.3, Color(0.9, 0.97, 1.0), _data.blast_radius)
	landed.emit(self, _to)
