class_name GroundIceWave
extends Node3D
## Bẫy phóng dải sóng băng sát sàn theo chu kỳ; chạm Player hoặc hết tầm sẽ sinh mảng IceSurface tạm từ ObjectPool.
## Chỉ bật _physics_process và monitoring trong lúc sóng đang chạy.

signal wave_launched
signal patch_spawned(patch: Area3D)

const SurfaceProbe := preload("res://objects/ice_hazards/_base/floor_surface_probe.gd")

@export_group("Wave")
@export_range(0.1, 30.0, 0.1) var wave_interval: float = 3.5
@export_range(2.0, 25.0, 0.5) var wave_speed: float = 10.0
@export_range(2.0, 30.0, 0.5) var wave_distance: float = 10.0
@export var wave_direction: Vector3 = Vector3(1.0, 0.0, 0.0):
	set(value):
		wave_direction = value
		_update_dir()
@export_range(1, 1000) var wave_damage: int = 100
@export_range(0.0, 20.0, 0.5) var wave_knockback: float = 4.5
@export var patch_size: Vector3 = Vector3(3.5, 2.0, 3.5)
@export_range(0.1, 20.0, 0.1) var patch_duration: float = 3.5

var _dir: Vector3 = Vector3.RIGHT
var _traveling: bool = false
var _traveled: float = 0.0

@onready var _wave_body: Area3D = $WaveBody
@onready var _patch_pool: ObjectPool = $PatchPool
@onready var _wave_timer: Timer = $WaveTimer


func _ready() -> void:
	set_process(false)
	set_physics_process(false)
	_update_dir()
	_wave_body.collision_layer = 0
	_wave_body.collision_mask = 2
	_wave_body.set_deferred(&"monitorable", false)
	_wave_body.set_deferred(&"monitoring", false)
	_wave_body.visible = false
	_wave_body.body_entered.connect(_on_wave_body_entered)
	_patch_pool.configure_instance = func(node: Node) -> void:
		if node is Node3D:
			(node as Node3D).top_level = true
	_wave_timer.one_shot = true
	_wave_timer.timeout.connect(_launch_wave)
	_wave_timer.start(maxf(wave_interval, 0.05))


func _exit_tree() -> void:
	if is_instance_valid(_patch_pool):
		_patch_pool.release_all()


func _physics_process(delta: float) -> void:
	if not _traveling:
		set_physics_process(false)
		return
	var step: float = wave_speed * delta
	_wave_body.position += _dir * step
	_traveled += step
	if _traveled >= wave_distance:
		_finish_wave()


func _update_dir() -> void:
	var flat := Vector3(wave_direction.x, 0.0, wave_direction.z)
	_dir = flat.normalized() if flat.length_squared() > 0.0001 else Vector3.RIGHT


func _launch_wave() -> void:
	if _traveling:
		return
	_traveling = true
	_traveled = 0.0
	_wave_body.position = Vector3(0.0, 0.25, 0.0)
	_wave_body.visible = true
	_wave_body.set_deferred(&"monitoring", true)
	set_physics_process(true)
	wave_launched.emit()


func _finish_wave() -> void:
	if not _traveling:
		return
	_traveling = false
	var hit_pos: Vector3 = _wave_body.global_position
	_wave_body.visible = false
	_wave_body.set_deferred(&"monitoring", false)
	set_physics_process(false)
	_spawn_patch.call_deferred(hit_pos)
	if is_inside_tree():
		_wave_timer.start(maxf(wave_interval, 0.05))


func _spawn_patch(world_pos: Vector3) -> void:
	if not is_instance_valid(self) or not is_inside_tree() or not is_instance_valid(_patch_pool):
		return
	var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state if get_world_3d() != null else null
	var probe: Dictionary = SurfaceProbe.probe_surface(space, world_pos, maxf(patch_size.x, patch_size.z) * 0.5)
	if not bool(probe.get("valid", false)):
		return
	var patch: Area3D = _patch_pool.acquire() as Area3D
	patch.top_level = true
	patch.global_position = probe["position"] as Vector3
	patch.global_basis = probe["basis"] as Basis
	var max_span: float = float(probe["radius"]) * 2.0
	patch.set(&"zone_size", Vector3(minf(patch_size.x, max_span), patch_size.y, minf(patch_size.z, max_span)))
	patch_spawned.emit(patch)
	get_tree().create_timer(maxf(patch_duration, 0.05)).timeout.connect(func() -> void:
		if is_instance_valid(self) and is_instance_valid(_patch_pool) and is_instance_valid(patch):
			_patch_pool.release(patch)
	)


func _on_wave_body_entered(body: Node3D) -> void:
	if not _traveling or not (body is Player):
		return
	var hurtbox: HurtboxComponent = body.get_node_or_null(^"HurtboxComponent") as HurtboxComponent
	if hurtbox != null:
		var info := DamageInfo.new(wave_damage, DamageInfo.Type.PHYSICAL, _dir * wave_knockback, self)
		info.direction = _dir
		hurtbox.receive_hit(info)
	_finish_wave()
