extends Node
## Trợ giúp cho ice_playground: cập nhật nhãn trạng thái Bão Tuyết / Sàn Nứt qua signal và hồi sinh quái sau khi chết.

const CHARGER_SCENE: PackedScene = preload("res://entities/enemies/ice/ice_charger/ice_charger.tscn")
const CASTER_SCENE: PackedScene = preload("res://entities/enemies/ice/frost_caster/frost_caster.tscn")
const STALKER_SCENE: PackedScene = preload("res://entities/enemies/ice/snow_stalker/snow_stalker.tscn")

@export var enemy_respawn_delay: float = 3.5

@onready var _root: Node3D = get_parent() as Node3D
@onready var _blizzard: Area3D = _root.get_node("Zone3_Blizzard") as Area3D
@onready var _blizzard_label: Label3D = _root.get_node("Label_Blizzard") as Label3D
@onready var _crack_label: Label3D = _root.get_node("Label_Cracking") as Label3D
@onready var _crack_center: Area3D = _root.get_node("Zone2_Crack2") as Area3D


func _ready() -> void:
	set_process(false)
	set_physics_process(false)
	if _blizzard != null and _blizzard_label != null:
		_blizzard.connect(&"phase_changed", _on_blizzard_phase_changed)
		_on_blizzard_phase_changed(int(_blizzard.call(&"get_phase")))
	if _crack_center != null and _crack_label != null:
		_crack_center.connect(&"state_changed", _on_crack_state_changed)
		_on_crack_state_changed(int(_crack_center.call(&"get_state")))
	_bind_respawn("Zone4_IceCharger", CHARGER_SCENE, Vector3(-15.0, 0.0, -18.0))
	_bind_respawn("Zone4_FrostCaster", CASTER_SCENE, Vector3(0.0, 0.0, -18.0))
	_bind_respawn("Zone4_SnowStalker", STALKER_SCENE, Vector3(15.0, 0.0, -17.0))


func _on_blizzard_phase_changed(phase: int) -> void:
	var tag: String = "NGHỈ"
	var color: Color = Color(0.75, 0.9, 1.0)
	if phase == 1:
		tag = "CẢNH BÁO!"
		color = Color(1.0, 0.85, 0.35)
	elif phase == 2:
		tag = "ĐANG THỔI (+X)"
		color = Color(0.45, 0.92, 1.0)
	_blizzard_label.text = "BÃO TUYẾT (BlizzardZone)\n[%s]" % tag
	_blizzard_label.modulate = color


func _on_crack_state_changed(state: int) -> void:
	var tag: String = "NGUYÊN"
	var color: Color = Color(0.75, 0.9, 1.0)
	if state == 1:
		tag = "SẮP NỨT!"
		color = Color(1.0, 0.88, 0.35)
	elif state == 2:
		tag = "NƯỚC LẠNH (Chậm + Lạnh)"
		color = Color(0.4, 0.72, 1.0)
	_crack_label.text = "SÀN BĂNG NỨT (CrackingIce)\n[%s]" % tag
	_crack_label.modulate = color


func _bind_respawn(node_name: String, scene: PackedScene, spawn_pos: Vector3) -> void:
	var enemy: Node = _root.get_node_or_null(node_name)
	if enemy == null:
		return
	enemy.connect(&"died", func(_dead: Enemy) -> void:
		_schedule_respawn(node_name, scene, spawn_pos)
	, CONNECT_ONE_SHOT)


func _schedule_respawn(node_name: String, scene: PackedScene, spawn_pos: Vector3) -> void:
	if not is_inside_tree():
		return
	get_tree().create_timer(enemy_respawn_delay).timeout.connect(func() -> void:
		if not is_instance_valid(_root) or not is_inside_tree():
			return
		var fresh: Node3D = scene.instantiate() as Node3D
		fresh.name = node_name
		fresh.position = spawn_pos
		_root.add_child(fresh)
		_bind_respawn(node_name, scene, spawn_pos)
	)
