extends Enemy
## Xạ thủ giữ chân trên đỉnh trụ, chỉ xoay Model và tay cung.

signal fired(direction: Vector3)

const SHOULDER := Vector3(-0.434, 1.395, 0.03)
const ELBOW := Vector3(-0.91, 1.38, 0.21)
const HAND := Vector3(-0.35, 1.455, 0.66)
const REST := Vector3(0.84, 0.0, 0.15)
const UPPER := Vector3(1.0386, 2.395, 0.6652)
const LOWER := Vector3(0.7914, 0.335, 0.9948)

@export_group("Bắn tên")
@export var arrow_speed: float = 12.0
@export var lifetime: float = 1.65
@export var muzzle_height: float = 1.06
@export var first_delay: float = 0.0
@export_range(0, 10) var mana_refund: int = 1

@export_group("Hiển thị tên")
@export var streak: QuadMesh
@export var arrow_material: StandardMaterial3D
@export var arrow_scale: Vector3 = Vector3(2.4, 2.4, 1.35)
@export var streak_color: Color = Color(0.02, 1.0, 0.68)

@onready var _skin: Node3D = $Model/Visual/ArcherSkin
@onready var _arm: Node3D = _skin.get_node("DrawArm")
@onready var _forearm: Node3D = _skin.get_node("Forearm")
@onready var _shaft: Node3D = _skin.get_node("Arrow")
@onready var _upper: Node3D = _skin.get_node("TopString")
@onready var _lower: Node3D = _skin.get_node("BottomString")
@onready var _pool: ObjectPool = $ArrowPool


func _ready() -> void:
	super()
	external_forces_enabled = false
	# Đầu nhìn theo +Z của Model, thân vẫn nghiêng để hai tay kéo cung.
	var hood: Node3D = _skin.get_node("Hood")
	hood.rotation.y = -_skin.rotation.y
	_pool.configure_instance = _prepare_arrow
	_pool.reserve(1)
	pose(0.0, false)


func _physics_process(delta: float) -> void:
	# Không gọi move_and_slide vì xạ thủ không tích lũy chuyển động hay lực ngoài.
	_pre_state_update(delta)
	state_machine.physics_update(delta)
	velocity = Vector3.ZERO


func resists_knockback() -> bool:
	return true


# Xạ thủ kế thừa góc xoay của phòng, còn Model xoay theo trục cục bộ.
func face_direction(direction: Vector3, delta: float) -> void:
	super(global_basis.inverse() * direction, delta)


func face_instantly(direction: Vector3) -> void:
	super(global_basis.inverse() * direction)


func get_facing_direction() -> Vector3:
	return model.global_basis.z.normalized()


func shoot(direction: Vector3) -> void:
	var arrow: ArrowProjectile = _pool.acquire() as ArrowProjectile
	var origin: Vector3 = global_position + Vector3.UP * muzzle_height
	arrow.global_position = origin
	arrow.launch(data.attack, arrow_speed, lifetime, direction, self, origin)
	fired.emit(direction)


func pose(draw: float, loaded: bool) -> void:
	var offset: Vector3 = REST * (1.0 - draw)
	_shaft.visible = loaded
	_shaft.position = offset
	_bend_arm(HAND + offset)
	_string(_upper, UPPER, HAND + offset)
	_string(_lower, LOWER, HAND + offset)


func _bend_arm(hand: Vector3) -> void:
	# Giải tam giác vai–khuỷu–tay để tay luôn nắm dây mà không co giãn mesh.
	var upper: Vector3 = ELBOW - SHOULDER
	var lower: Vector3 = HAND - ELBOW
	var reach: Vector3 = hand - SHOULDER
	var axis: Vector3 = reach.normalized()
	var bend: Vector3 = upper.cross(lower).cross(axis).normalized()
	var along: float = (upper.length_squared() - lower.length_squared() + reach.length_squared()) / (2.0 * reach.length())
	var elbow: Vector3 = SHOULDER + axis * along - bend * sqrt(maxf(0.0, upper.length_squared() - along * along))
	var rotation_arm := Basis(Quaternion(upper.normalized(), (elbow - SHOULDER).normalized()))
	_arm.transform = Transform3D(rotation_arm, SHOULDER - rotation_arm * SHOULDER)
	_forearm.transform = Transform3D(Basis(Quaternion(lower.normalized(), (hand - elbow).normalized())), elbow)


func _string(line: Node3D, tip: Vector3, hand: Vector3) -> void:
	var axis: Vector3 = hand - tip
	var side: Vector3 = axis.cross(Vector3.BACK).normalized()
	line.transform = Transform3D(Basis(side, axis, side.cross(axis).normalized()), tip)


func _prepare_arrow(node: Node) -> void:
	var arrow: ArrowProjectile = node as ArrowProjectile
	arrow.collision_mask = 3
	arrow.target_mask = 2
	var model: Node3D = arrow.get_node("Model")
	model.scale *= arrow_scale
	model.position.z *= arrow_scale.z
	var shaft: MeshInstance3D = model.get_node("GoldenArrow")
	shaft.material_override = arrow_material
	var trail: MeshInstance3D = arrow.get_node("Trail")
	trail.mesh = streak
	var glow: ShaderMaterial = trail.material_override as ShaderMaterial
	glow.set_shader_parameter(&"tint", streak_color)
	arrow.finished.connect(_pool.release)
