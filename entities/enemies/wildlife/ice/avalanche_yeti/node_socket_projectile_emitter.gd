class_name NodeSocketProjectileEmitter
extends EnemyProjectileEmitter
## Model không có Skeleton3D (rig bằng node rỗng): gắn vật cầm tay vào node ổ cắm theo tên,
## lớp cha lo phần còn lại (hiện lúc bốc, đạn bay ra từ đúng chỗ vật cầm tay).

## Tên node ổ cắm trong Model (vd. Hand_R xuất từ Blender)
@export var socket_name: StringName = &"Hand_R"


func _ready() -> void:
	super()
	var socket: Node3D = _actor.get_node(^"Model").find_child(String(socket_name), true, false) as Node3D
	assert(socket != null, "Không tìm thấy ổ cắm %s" % socket_name)
	for skill: EnemySkillData in (_actor.data as WildEnemyData).skills:
		var ranged: ProjectileSkillData = skill as ProjectileSkillData
		if ranged == null or ranged.held_visual_scene == null or _held.has(ranged):
			continue
		var held: Node3D = ranged.held_visual_scene.instantiate() as Node3D
		socket.add_child(held)
		held.visible = false
		_held[ranged] = held
