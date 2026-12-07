class_name SnowStalker
extends "res://entities/enemies/_base/enemy.gd"
## Thú săn tuyết sâu: dùng signal area_entered/exited nghe vùng DeepSnow (layer 11) để tăng tốc trong tuyết,
## đối lập với Player bị chậm khi đi vào tuyết sâu.

signal snow_state_changed(in_snow: bool)

const StalkerDataScript := preload("res://entities/enemies/ice/snow_stalker/snow_stalker_data.gd")
const DeepSnowScript := preload("res://objects/ice_puzzle/deep_snow/deep_snow.gd")

var stalker_data: Variant

var _snow_zones: int = 0
var _anim_frozen: bool = false

@onready var _snow_detector: Area3D = $SnowDetector


func _ready() -> void:
	stalker_data = data as StalkerDataScript
	assert(stalker_data != null, "%s: EnemyData phải là SnowStalkerData" % name)
	super()
	_snow_detector.area_entered.connect(_on_snow_area_entered)
	_snow_detector.area_exited.connect(_on_snow_area_exited)
	_apply_snow_speed()


func is_in_snow() -> bool:
	return _snow_zones > 0


## Mesh gốc kế thừa hệ scale 0.00648 của Werewolf_Root nhưng Skin bind_pose bù lại 154x,
## nên dùng transform của Rig (theo mét) để AABB phản ánh đúng kích thước hiển thị (cho FrozenShell và test).
func get_model_aabb() -> AABB:
	var rig: Node3D = get_node_or_null(^"Model/Visual/Rig") as Node3D
	if rig == null:
		return super()
	var box := AABB(global_position, Vector3.ZERO)
	var first := true
	for node: Node in rig.find_children("*", "MeshInstance3D", true, false):
		var mesh_node := node as MeshInstance3D
		if not mesh_node.is_visible_in_tree() or mesh_node.mesh == null:
			continue
		var b: AABB = rig.global_transform * mesh_node.get_aabb()
		box = b if first else box.merge(b)
		first = false
	return super() if first else box


func play_anim(anim_name: StringName) -> void:
	super(_resolve_clip(anim_name))


func play_action(anim_name: StringName, speed: float = 1.0, blend: float = -1.0) -> void:
	super(_resolve_clip(anim_name), speed, blend)


func _action_clip(anim_name: StringName) -> StringName:
	return _resolve_clip(anim_name)


func set_animation_frozen(frozen: bool) -> void:
	_anim_frozen = frozen
	_apply_anim_speed()


func _on_snow_area_entered(area: Area3D) -> void:
	if area.get_script() != DeepSnowScript:
		return
	var was_in_snow: bool = _snow_zones > 0
	_snow_zones += 1
	_apply_snow_speed()
	if not was_in_snow:
		snow_state_changed.emit(true)


func _on_snow_area_exited(area: Area3D) -> void:
	if area.get_script() != DeepSnowScript:
		return
	var was_in_snow: bool = _snow_zones > 0
	_snow_zones = maxi(_snow_zones - 1, 0)
	_apply_snow_speed()
	if was_in_snow and _snow_zones == 0:
		snow_state_changed.emit(false)


func _apply_snow_speed() -> void:
	if stalker_data == null:
		return
	move_speed_scale = float(
		stalker_data.get(&"snow_speed_mult") if _snow_zones > 0 else stalker_data.get(&"normal_speed_mult")
	)
	_apply_anim_speed()


func _apply_anim_speed() -> void:
	if _anim == null:
		return
	if _anim_frozen:
		_anim.speed_scale = 0.0
		return
	if stalker_data == null:
		_anim.speed_scale = 1.0
		return
	_anim.speed_scale = float(
		stalker_data.get(&"snow_anim_speed_mult") if _snow_zones > 0 else stalker_data.get(&"normal_anim_speed_mult")
	)


func _resolve_clip(logical_name: StringName) -> StringName:
	if stalker_data == null:
		return logical_name
	match logical_name:
		EnemyState.ANIM_IDLE:
			return stalker_data.anim_idle
		EnemyState.ANIM_WALK:
			return stalker_data.anim_walk
		EnemyState.ANIM_RUN:
			return stalker_data.anim_run
		EnemyState.ANIM_HURT:
			return stalker_data.anim_hurt
		EnemyState.ANIM_DEATH:
			return stalker_data.anim_death
		&"Attack":
			return stalker_data.anim_attack
	return logical_name
