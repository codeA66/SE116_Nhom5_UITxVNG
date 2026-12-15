class_name FallingIcicle
extends Node3D
## Nhũ băng rơi: mặc định ở chế độ TREMOR (chỉ rơi khi có rung chấn trong tầm nghe), hỗ trợ PERIODIC và ONE_SHOT (ObjectPool).
## Tắt hoàn toàn _process và _physics_process, chỉ chạy bằng Timer và signal rung chấn.

signal phase_changed(phase: int)
signal impacted(world_position: Vector3, hit_count: int)
signal finished(icicle: FallingIcicle)

enum IciclePhase { REST, WARN }
enum TriggerMode { TREMOR, PERIODIC, ONE_SHOT }

const TremorBus := preload("res://objects/ice_hazards/_base/ice_tremor_bus.gd")
const SurfaceProbe := preload("res://objects/ice_hazards/_base/floor_surface_probe.gd")

@export_group("Icicle")
@export var trigger_mode: TriggerMode = TriggerMode.TREMOR:
	set(value):
		trigger_mode = value
		if is_node_ready():
			_sync_subscription()
			if _phase == IciclePhase.REST:
				_enter_rest(false)
@export_range(0.05, 30.0, 0.05) var rest_duration: float = 3.0
@export_range(0.05, 10.0, 0.05) var warn_duration: float = 1.0
## Bán kính lắng nghe rung chấn (0 = nghe toàn map)
@export_range(0.0, 80.0, 0.5) var listen_radius: float = 22.0
## Thời gian hồi tối thiểu giữa hai lần rung chấn kích hoạt chông này
@export_range(0.0, 20.0, 0.1) var tremor_cooldown: float = 2.0
@export_range(0.5, 8.0, 0.1) var impact_radius: float = 2.2:
	set(value):
		impact_radius = value
		if is_node_ready():
			_sync_ring()
@export_range(1, 1000) var impact_damage: int = 200
@export_range(0.0, 20.0, 0.5) var impact_knockback: float = 5.0
## Điểm rung chấn nhỏ cộng thêm mỗi khi chông băng rơi chạm đất
@export_range(0.0, 10.0, 0.5) var impact_tremor_points: float = 1.5
@export_range(0.0, 60.0, 0.5) var impact_tremor_radius: float = 22.0

var _phase: IciclePhase = IciclePhase.REST
var _attack: AttackData
var _cooldown_end_msec: int = 0
var _subscribed: bool = false

@onready var _ring: MeshInstance3D = $WarningRing
@onready var _explosion: ExplosionComponent = $ExplosionComponent
@onready var _timer: Timer = $CycleTimer


func _ready() -> void:
	set_process(false)
	set_physics_process(false)
	_sync_ring()
	_timer.one_shot = true
	if not _timer.timeout.is_connected(_on_timeout):
		_timer.timeout.connect(_on_timeout)
	_sync_subscription()
	_enter_rest(false)


func _enter_tree() -> void:
	if is_node_ready():
		_sync_subscription()


func _exit_tree() -> void:
	_unsubscribe()


func get_phase() -> int:
	return _phase


func trigger_now() -> void:
	_enter_warn()


func align_to_surface(normal: Vector3) -> void:
	if _ring == null:
		return
	var up: Vector3 = normal.normalized()
	_ring.basis = SurfaceProbe.align_basis_to_normal(up)
	_ring.position = up * 0.095


func pool_acquired() -> void:
	trigger_mode = TriggerMode.ONE_SHOT
	_unsubscribe()
	_cooldown_end_msec = 0
	if _timer != null:
		_timer.stop()
	_phase = IciclePhase.REST
	if _ring != null:
		_ring.visible = false
		_ring.basis = Basis.IDENTITY
		_ring.position = Vector3(0.0, 0.095, 0.0)


func pool_released() -> void:
	_unsubscribe()
	if _timer != null:
		_timer.stop()
	_phase = IciclePhase.REST
	if _ring != null:
		_ring.visible = false


func _sync_subscription() -> void:
	if trigger_mode == TriggerMode.TREMOR and is_inside_tree():
		if not _subscribed:
			TremorBus.subscribe(_on_tremor)
			_subscribed = true
	else:
		_unsubscribe()


func _unsubscribe() -> void:
	if _subscribed:
		TremorBus.unsubscribe(_on_tremor)
		_subscribed = false


func _sync_ring() -> void:
	if _ring == null:
		return
	var cyl: CylinderMesh = _ring.mesh as CylinderMesh
	if cyl == null:
		cyl = CylinderMesh.new()
	else:
		cyl = cyl.duplicate() as CylinderMesh
	cyl.top_radius = impact_radius
	cyl.bottom_radius = impact_radius
	cyl.height = 0.03
	_ring.mesh = cyl
	_ring.position.y = 0.095


func _enter_rest(emit_change: bool) -> void:
	_phase = IciclePhase.REST
	if _ring != null:
		_ring.visible = false
	if _timer != null:
		if trigger_mode == TriggerMode.PERIODIC:
			_timer.start(maxf(rest_duration, 0.02))
		else:
			_timer.stop()
	if emit_change:
		phase_changed.emit(_phase)


func _enter_warn() -> void:
	_phase = IciclePhase.WARN
	if _ring != null:
		var visible_on_floor: bool = true
		if trigger_mode != TriggerMode.ONE_SHOT and get_world_3d() != null:
			var probe: Dictionary = SurfaceProbe.probe_surface(get_world_3d().direct_space_state, global_position, impact_radius)
			if bool(probe.get("valid", false)):
				align_to_surface(probe["normal"] as Vector3)
			else:
				visible_on_floor = false
		_ring.visible = visible_on_floor
	if _timer != null:
		_timer.start(maxf(warn_duration, 0.02))
	phase_changed.emit(_phase)


func _on_tremor(world_pos: Vector3, radius: float, _intensity: float, source: Node) -> void:
	if trigger_mode != TriggerMode.TREMOR or source == self or source is FallingIcicle or _phase == IciclePhase.WARN:
		return
	if Time.get_ticks_msec() < _cooldown_end_msec:
		return
	var dx: float = global_position.x - world_pos.x
	var dz: float = global_position.z - world_pos.z
	var dist_sq: float = dx * dx + dz * dz
	if radius > 0.0 and dist_sq > radius * radius:
		return
	if listen_radius > 0.0 and dist_sq > listen_radius * listen_radius:
		return
	var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state if get_world_3d() != null else null
	if not SurfaceProbe.is_same_room(space, world_pos, global_position):
		return
	_enter_warn()


func _on_timeout() -> void:
	if _phase == IciclePhase.REST:
		_enter_warn()
		return
	if _attack == null:
		_attack = AttackData.new()
	_attack.damage = impact_damage
	_attack.knockback = impact_knockback
	_attack.damage_type = DamageInfo.Type.PHYSICAL
	_explosion.attack = _attack
	_explosion.radius = impact_radius
	var hits: int = _explosion.explode(self)
	_cooldown_end_msec = Time.get_ticks_msec() + int(tremor_cooldown * 1000.0)
	if impact_tremor_points > 0.0 and impact_tremor_radius > 0.0:
		TremorBus.emit_tremor(global_position, impact_tremor_radius, impact_tremor_points, self)
	impacted.emit(global_position, hits)
	if trigger_mode == TriggerMode.ONE_SHOT:
		_phase = IciclePhase.REST
		if _ring != null:
			_ring.visible = false
		finished.emit(self)
	else:
		_enter_rest(true)
