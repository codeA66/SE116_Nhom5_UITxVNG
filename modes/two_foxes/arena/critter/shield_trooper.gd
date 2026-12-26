class_name ShieldTrooper
extends Character
## Lính Khiên: khiên dày, kiếm chém không thủng, gió thổi không bay. Dây quét ngã sấp thì mới lộ lưng.
## Húc hăng nên cũng tự lao xuống vực nếu bị né khéo.

@warning_ignore("unused_signal")
signal defeated(trooper: ShieldTrooper)
signal flipped

@export var data: ShieldTrooperData

var foxes: Array[TwoFox] = []
var target: TwoFox
## Vận tốc trượt lúc vừa bị quét ngã
var slide: Vector3 = Vector3.ZERO
var fell: bool = false

var _charge_cooldown: float = 0.0

@onready var shape_model: Node3D = $Model/Visual
@onready var anim: AnimationPlayer = $AnimationPlayer
@onready var telegraph: MeshInstance3D = $Model/Telegraph
@onready var rope_target: RopeTarget = $RopeTarget
@onready var sfx: FoxSfx = $Sfx
@onready var _hurtbox: HurtboxComponent = $HurtboxComponent
@onready var _health: HealthComponent = $HealthComponent


func _ready() -> void:
	super()
	_hurtbox.add_hit_interceptor(_block_with_shield)
	_health.died.connect(die)
	rope_target.touched.connect(_on_rope)


func _physics_process(delta: float) -> void:
	_charge_cooldown = maxf(_charge_cooldown - delta, 0.0)
	super(delta)
	if not fell and global_position.y < -data.fall_depth and state_machine.current_state.name != &"Dead":
		fell = true
		state_machine.transition_to(&"Dead")


func is_flipped() -> bool:
	return state_machine.current_state.name == &"Flipped"


func is_dead() -> bool:
	return state_machine.current_state.name == &"Dead"


func pick_target() -> TwoFox:
	target = null
	var best := INF
	for fox: TwoFox in foxes:
		if fox.is_off_ground():
			continue
		var distance := distance_to(fox)
		if distance < best:
			best = distance
			target = fox
	return target


func distance_to(fox: TwoFox) -> float:
	return Vector2(fox.global_position.x - global_position.x, fox.global_position.z - global_position.z).length()


func direction_to(fox: TwoFox) -> Vector3:
	var offset := fox.global_position - global_position
	offset.y = 0.0
	return offset.normalized()


func can_charge() -> bool:
	return _charge_cooldown <= 0.0


func start_charge_cooldown() -> void:
	_charge_cooldown = data.charge_cooldown


## Đi bộ thì biết dừng ở mép; lúc húc thì không
func has_ground_ahead(direction: Vector3) -> bool:
	var ahead := global_position + direction * data.edge_look
	var query := PhysicsRayQueryParameters3D.create(ahead + Vector3.UP, ahead + Vector3.DOWN, RopeLink.WORLD_MASK)
	return not get_world_3d().direct_space_state.intersect_ray(query).is_empty()


func flip(push: Vector3) -> void:
	if is_dead():
		return
	slide = push
	if is_flipped():
		return
	flipped.emit()
	state_machine.transition_to(&"Flipped")


func die() -> void:
	if not is_dead():
		state_machine.transition_to(&"Dead")


func _block_with_shield(info: DamageInfo) -> bool:
	if is_flipped():
		return false
	sfx.play(&"clank")
	wind_receiver.push(info.direction * data.shield_knockback)
	return true


func _on_rope(normal: Vector3, speed: float, depth: float) -> void:
	# Tốc độ tương đối: lính đang húc mà đâm vào dây căng cũng tự vấp
	var relative := speed - velocity.dot(normal)
	if is_flipped():
		if speed > 0.0:
			slide += normal * maxf(speed - slide.dot(normal), 0.0)
	elif relative >= data.trip_speed:
		flip(normal * clampf(maxf(speed, relative * 0.6), data.slide_speed.x, data.slide_speed.y))
	else:
		velocity += normal * maxf(depth * 6.0 - velocity.dot(normal), 0.0)

