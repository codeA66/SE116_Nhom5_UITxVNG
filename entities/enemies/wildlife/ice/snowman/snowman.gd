class_name Snowman
extends Enemy
## Người tuyết ném cầu tuyết. Hành vi đánh nằm ở state SnowmanKite (giữ khoảng cách, trượt ngang, đứng lại khi ném).
## Không có chân nên di chuyển bằng cách trượt: thân nghiêng theo hướng trượt, đứng yên thì thẳng lại.

const SNOWBALL := preload("res://entities/enemies/wildlife/ice/snowman/projectile/snowball.tscn")
const WINDUP_TIME := 0.5
const THROW_TIME := 0.42
const RELEASE_TIME := 0.13

@export_group("Slide Look")
## Góc nghiêng tối đa khi trượt hết tốc độ (độ)
@export_range(0.0, 45.0, 0.5) var lean_angle: float = 12.0
## Độ nhanh nghiêng / thẳng lại (lớn = bám vận tốc gấp)
@export_range(0.1, 30.0, 0.1) var lean_speed: float = 8.0

@onready var _skin: Node3D = $Model/Visual/SnowmanSkin
@onready var _hand: Node3D = _skin.find_child("Hand_R", true, false) as Node3D


func _ready() -> void:
	_build_animations()
	super()


func _pre_state_update(delta: float) -> void:
	super(delta)
	_update_lean(delta)


## Clip hành động (Windup / Throw) còn đang chạy không
func is_action_playing() -> bool:
	return _anim.is_playing() and _anim.current_animation != &"Idle"


func get_slip_recovery_state() -> StringName:
	return &"Dead" if is_dead() else (&"SnowmanGuard" if has_target() else &"Idle")


func _release_snowball() -> void:
	if not has_target() or is_dead():
		return
	var ball := SNOWBALL.instantiate()
	var scope := get_attack_pool_scope()
	scope.add_child(ball)
	ball.launch(_hand.global_position, target.global_position + Vector3.UP * 0.65, self, data.attack)


func _build_animations() -> void:
	_anim.root_node = ^".."
	var body := _skin.find_child("Body", true, false) as Node3D
	var head := _skin.find_child("Head", true, false) as Node3D
	var arm := _skin.find_child("Arm_R", true, false) as Node3D
	var other_arm := _skin.find_child("Arm_L", true, false) as Node3D
	var library := AnimationLibrary.new()
	var idle := _clip(library, &"Idle", 1.6)
	idle.loop_mode = Animation.LOOP_LINEAR
	var windup := _clip(library, &"Windup", WINDUP_TIME)
	var toss := _clip(library, &"Throw", THROW_TIME)
	var hurt := _clip(library, &"Hurt", 0.35)
	var death := _clip(library, &"Death", 0.8)
	var neutral := _clip(library, &"RESET", 0.05)

	for part: Node3D in [body, head, arm, other_arm]:
		_rotation(neutral, part, [0.0], [Vector3.ZERO])
		_rotation(idle, part, [0.0, 0.8, 1.6], [Vector3.ZERO, Vector3(0, 0, 0.035), Vector3.ZERO])
		_rotation(hurt, part, [0.0, 0.08, 0.35], [Vector3.ZERO, Vector3(-0.17, 0, 0.1), Vector3.ZERO])
		var tilt := Vector3(0.12, 0, 1.3) if part == body else Vector3(0.2, 0.25, 0.2)
		_rotation(death, part, [0.0, 0.24, 0.8], [Vector3.ZERO, Vector3(-0.10, 0, 0), tilt])

	var raised := Vector3(-0.10, 1.12, -0.72)
	var released := Vector3(-0.08, -0.95, -0.24)
	_rotation(windup, arm, [0.0, WINDUP_TIME], [Vector3.ZERO, raised])
	_rotation(windup, body, [0.0, WINDUP_TIME], [Vector3.ZERO, Vector3(0.08, -0.18, 0)])
	_rotation(toss, arm, [0.0, RELEASE_TIME, THROW_TIME], [raised, released, Vector3.ZERO])
	_rotation(toss, body, [0.0, RELEASE_TIME, THROW_TIME], [Vector3(0.08, -0.18, 0), Vector3(-0.1, 0.14, 0), Vector3.ZERO])
	var body_path := NodePath("%s:position" % get_path_to(body))
	_track(death, body_path, [0.0, 0.8], [body.position, body.position - Vector3.UP * 0.44])
	_track(neutral, body_path, [0.0], [body.position])
	var release_track := toss.add_track(Animation.TYPE_METHOD)
	toss.track_set_path(release_track, ^".")
	toss.track_insert_key(release_track, RELEASE_TIME, {"method": &"_release_snowball", "args": []})
	_anim.add_animation_library(&"", library)


func _clip(library: AnimationLibrary, clip_name: StringName, length: float) -> Animation:
	var clip := Animation.new()
	clip.length = length
	library.add_animation(clip_name, clip)
	return clip


func _rotation(clip: Animation, part: Node3D, times: Array[float], offsets: Array[Vector3]) -> void:
	var values: Array = []
	for offset in offsets:
		values.append(part.rotation + offset)
	_track(clip, NodePath("%s:rotation" % get_path_to(part)), times, values)


func _track(clip: Animation, path: NodePath, times: Array[float], values: Array) -> void:
	var track := clip.add_track(Animation.TYPE_VALUE)
	clip.track_set_path(track, path)
	for index in times.size():
		clip.track_insert_key(track, times[index], values[index])


## Nghiêng skin theo vận tốc trong hệ của Model (Model đã xoay nhìn cáo): trượt tới thì cúi tới, trượt ngang thì
## nghiêng sang. Animation chỉ xoay các phần con (Body, Head, Arm) nên xoay skin không đè lên clip
func _update_lean(delta: float) -> void:
	var local := model.global_basis.inverse() * Vector3(velocity.x, 0.0, velocity.z)
	var limit := deg_to_rad(lean_angle)
	var speed := maxf(movement.max_speed, 0.01)
	@warning_ignore("shadowed_variable_base_class")
	var target := Vector3(clampf(local.z / speed, -1.0, 1.0) * limit, 0.0, -clampf(local.x / speed, -1.0, 1.0) * limit)
	if is_dead():
		target = Vector3.ZERO
	var weight := 1.0 - exp(-lean_speed * delta)
	_skin.rotation.x = lerpf(_skin.rotation.x, target.x, weight)
	_skin.rotation.z = lerpf(_skin.rotation.z, target.z, weight)
