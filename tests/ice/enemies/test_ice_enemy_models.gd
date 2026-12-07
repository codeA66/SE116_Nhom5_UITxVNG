extends Node
## Unit test model & animation cho IceCharger (Golem Băng) và SnowStalker (Cáo Tuyết). Viết TRƯỚC khi code (TDD).
## Chạy: mở tests/ice/enemies/test_ice_enemy_models.tscn rồi F6, hoặc headless. Không ghi save thật.
##
## ===== USE CASE =====
## UC1 IceCharger dùng model Ice Golem khối hộp gắn xương Armored_Polar_Bear (23 xương), cao tương đương bản cũ (~1.65 m).
## UC2 IceCharger có đủ animation dùng lại + GolemActions/ChargeWindup & GolemActions/Stunned, state ChargeAttack & Stunned phát đúng clip.
## UC3 SnowStalker dùng model Snow Fox nhỏ hơn gắn xương Werewolf (56 xương), cao ~1.0 m.
## UC4 SnowStalker có đủ animation dùng lại + FoxActions/Hurt, tốc độ animation tăng trong DeepSnow và dừng hẳn khi đóng băng.
##
## ===== TEST CASE =====
## TC1 (UC1) IceCharger ẩn Body/Eye tạm, có Rig + Skeleton3D >= 20 xương + MeshInstance3D hiển thị, AABB cao trong [1.45, 1.95] m, chân sát y=0.
## TC2 (UC2) IceCharger AnimationPlayer đủ 6 clip, track của ChargeWindup & Stunned hợp lệ, ChargeAttack phát ChargeWindup rồi Running_A, Stunned phát Stunned.
## TC3 (UC3) SnowStalker ẩn Body/Eye tạm, có Rig + Skeleton3D >= 50 xương + MeshInstance3D hiển thị, AABB cao trong [0.80, 1.25] m (< IceCharger), chân sát y=0.
## TC4 (UC4) SnowStalker AnimationPlayer đủ 6 clip, track của FoxActions/Hurt hợp lệ, vào DeepSnow tăng speed_scale > 1.0, rời về <= 1.0, đóng băng giữ 0.0.

const SANDBOX_PATH: String = "res://tests/ice/sandbox/ice_sandbox.tscn"
const CHARGER_PATH: String = "res://entities/enemies/ice/ice_charger/ice_charger.tscn"
const STALKER_PATH: String = "res://entities/enemies/ice/snow_stalker/snow_stalker.tscn"
const DEEP_SNOW_PATH: String = "res://objects/ice_puzzle/deep_snow/deep_snow.tscn"

var _fails: int = 0
var _lv: Node
var _p: Player


func _ready() -> void:
	if GameState.progress_changed.is_connected(SaveManager.save_game):
		GameState.progress_changed.disconnect(SaveManager.save_game)
	if GameState.progress_committed.is_connected(SaveManager.save_game):
		GameState.progress_committed.disconnect(SaveManager.save_game)
	_run.call_deferred()


func _run() -> void:
	GameState.replace_progress(PlayerProgress.new())
	_lv = (load(SANDBOX_PATH) as PackedScene).instantiate()
	get_tree().root.add_child(_lv)
	await ZoneRoot.wait_combat_ready(_lv)
	await _f(4)
	_p = _lv.get_node("Player") as Player
	_p.get_node("HurtboxComponent").set_invincible(9999.0)

	var charger_scene: PackedScene = load(CHARGER_PATH) as PackedScene
	var stalker_scene: PackedScene = load(STALKER_PATH) as PackedScene
	var snow_scene: PackedScene = load(DEEP_SNOW_PATH) as PackedScene
	_check(charger_scene != null and stalker_scene != null and snow_scene != null, "setup: tải được scene IceCharger, SnowStalker, DeepSnow")
	if charger_scene == null or stalker_scene == null or snow_scene == null:
		_finish()
		return

	var charger_height: float = await _tc1_and_tc2_ice_charger(charger_scene)
	await _tc3_and_tc4_snow_stalker(stalker_scene, snow_scene, charger_height)
	_finish()


func _tc1_and_tc2_ice_charger(charger_scene: PackedScene) -> float:
	var charger: Enemy = charger_scene.instantiate() as Enemy
	charger.position = Vector3(0.0, 0.0, -10.0)
	_lv.add_child(charger)
	await _f(3)

	var body_node := charger.get_node_or_null(^"Model/Visual/Body") as MeshInstance3D
	var eye_node := charger.get_node_or_null(^"Model/Visual/Eye") as MeshInstance3D
	var rig_node := charger.get_node_or_null(^"Model/Visual/Rig") as Node3D
	_check(body_node != null and not body_node.visible, "TC1: IceCharger đã ẩn mesh Body tạm")
	_check(eye_node != null and not eye_node.visible, "TC1: IceCharger đã ẩn mesh Eye tạm")
	_check(rig_node != null, "TC1: IceCharger có node Model/Visual/Rig")

	var skel: Skeleton3D = _find_first_skeleton(rig_node)
	var mesh_count: int = _count_visible_meshes(rig_node)
	_check(skel != null and skel.get_bone_count() >= 20, "TC1: IceCharger giữ rig xương >= 20 xương (thực tế=%d)" % (skel.get_bone_count() if skel else 0))
	_check(mesh_count >= 1, "TC1: IceCharger Rig có >= 1 MeshInstance3D hiển thị (thực tế=%d)" % mesh_count)

	var aabb: AABB = charger.get_model_aabb()
	var height: float = aabb.size.y
	var bottom_offset: float = aabb.position.y - charger.global_position.y
	_check(height >= 1.45 and height <= 1.95, "TC1: chiều cao IceCharger trong [1.45, 1.95] m (thực tế=%.3f m)" % height)
	_check(bottom_offset >= -0.25 and bottom_offset <= 0.25, "TC1: chân IceCharger sát y=0 (offset=%.3f m)" % bottom_offset)

	var anim: AnimationPlayer = charger.get_node_or_null(^"AnimationPlayer") as AnimationPlayer
	var required_clips: Array[StringName] = [
		&"General/Idle_A",
		&"MovementBasic/Walking_A",
		&"MovementBasic/Running_A",
		&"GolemActions/ChargeWindup",
		&"GolemActions/Stunned",
		&"General/Death_A",
	]
	var has_all: bool = anim != null
	if anim != null:
		for clip: StringName in required_clips:
			if not anim.has_animation(clip):
				has_all = false
				print("  missing clip: ", clip)
	_check(has_all, "TC2: IceCharger AnimationPlayer có đủ 6 clip bắt buộc")
	_check(_tracks_resolve(anim, &"GolemActions/ChargeWindup"), "TC2: mọi track của GolemActions/ChargeWindup trỏ đúng node/xương")
	_check(_tracks_resolve(anim, &"GolemActions/Stunned"), "TC2: mọi track của GolemActions/Stunned trỏ đúng node/xương")

	# Kiểm tra state ChargeAttack -> windup rồi charge -> Stunned phát đúng clip
	var wall := StaticBody3D.new()
	wall.collision_layer = 1
	var wall_shape := CollisionShape3D.new()
	var wall_box := BoxShape3D.new()
	wall_box.size = Vector3(6.0, 3.0, 1.0)
	wall_shape.shape = wall_box
	wall_shape.position = Vector3(0.0, 1.5, 0.0)
	wall.add_child(wall_shape)
	wall.position = Vector3(0.0, 0.0, -5.0)
	_lv.add_child(wall)

	_p.teleport(Vector3(0.0, 0.1, -2.5), Vector3.FORWARD)
	var sm: StateMachine = charger.get_node("StateMachine") as StateMachine
	var saw_windup_anim: bool = false
	var saw_charge_run_anim: bool = false
	var saw_stunned_anim: bool = false
	for i: int in 90:
		await _wait(0.04)
		var cur: Node = sm.current_state
		var cur_anim: StringName = anim.current_animation if anim != null else &""
		if cur != null and cur.name == &"ChargeAttack":
			if cur_anim == &"GolemActions/ChargeWindup":
				saw_windup_anim = true
			elif cur_anim == &"MovementBasic/Running_A":
				saw_charge_run_anim = true
		elif cur != null and cur.name == &"Stunned":
			if cur_anim == &"GolemActions/Stunned":
				saw_stunned_anim = true
				break

	_check(saw_windup_anim, "TC2: ChargeAttack windup phát GolemActions/ChargeWindup")
	_check(saw_charge_run_anim, "TC2: ChargeAttack lao húc phát MovementBasic/Running_A")
	_check(saw_stunned_anim, "TC2: Stunned phát GolemActions/Stunned")

	wall.queue_free()
	charger.queue_free()
	await _f(2)
	return height


func _tc3_and_tc4_snow_stalker(stalker_scene: PackedScene, snow_scene: PackedScene, charger_height: float) -> void:
	var snow: Area3D = snow_scene.instantiate() as Area3D
	snow.set(&"zone_size", Vector3(8.0, 2.0, 4.0))
	snow.position = Vector3(12.0, 0.0, -8.0)
	_lv.add_child(snow)

	var stalker: Enemy = stalker_scene.instantiate() as Enemy
	stalker.position = Vector3(12.0, 0.0, -14.0)
	_lv.add_child(stalker)
	await _f(4)

	var body_node := stalker.get_node_or_null(^"Model/Visual/Body") as MeshInstance3D
	var eye_node := stalker.get_node_or_null(^"Model/Visual/Eye") as MeshInstance3D
	var rig_node := stalker.get_node_or_null(^"Model/Visual/Rig") as Node3D
	_check(body_node != null and not body_node.visible, "TC3: SnowStalker đã ẩn mesh Body tạm")
	_check(eye_node != null and not eye_node.visible, "TC3: SnowStalker đã ẩn mesh Eye tạm")
	_check(rig_node != null, "TC3: SnowStalker có node Model/Visual/Rig")

	var skel: Skeleton3D = _find_first_skeleton(rig_node)
	var mesh_count: int = _count_visible_meshes(rig_node)
	_check(skel != null and skel.get_bone_count() >= 50, "TC3: SnowStalker giữ rig xương >= 50 xương (thực tế=%d)" % (skel.get_bone_count() if skel else 0))
	_check(mesh_count >= 1, "TC3: SnowStalker Rig có >= 1 MeshInstance3D hiển thị (thực tế=%d)" % mesh_count)

	var aabb: AABB = stalker.get_model_aabb()
	var height: float = aabb.size.y
	var bottom_offset: float = aabb.position.y - stalker.global_position.y
	_check(height >= 0.80 and height <= 1.25, "TC3: chiều cao SnowStalker trong [0.80, 1.25] m (thực tế=%.3f m)" % height)
	_check(charger_height <= 0.0 or height < charger_height, "TC3: SnowStalker nhỏ hơn IceCharger (%.3f < %.3f)" % [height, charger_height])
	_check(bottom_offset >= -0.25 and bottom_offset <= 0.25, "TC3: chân SnowStalker sát y=0 (offset=%.3f m)" % bottom_offset)

	var anim: AnimationPlayer = stalker.get_node_or_null(^"AnimationPlayer") as AnimationPlayer
	var required_clips: Array[StringName] = [&"idle", &"walk", &"run", &"attack", &"death", &"FoxActions/Hurt"]
	var has_all: bool = anim != null
	if anim != null:
		for clip: StringName in required_clips:
			if not anim.has_animation(clip):
				has_all = false
				print("  missing clip: ", clip)
	_check(has_all, "TC4: SnowStalker AnimationPlayer có đủ 6 clip bắt buộc")
	_check(_tracks_resolve(anim, &"FoxActions/Hurt"), "TC4: mọi track của FoxActions/Hurt trỏ đúng node/xương")

	# Ngoài tuyết
	_check(anim != null and anim.speed_scale <= 1.0, "TC4: ngoài DeepSnow speed_scale <= 1.0 (thực tế=%.2f)" % (anim.speed_scale if anim else -1.0))

	# Vào tuyết
	stalker.teleport(Vector3(12.0, 0.1, -8.0), Vector3.FORWARD)
	await _f(5)
	_check(anim != null and anim.speed_scale > 1.0, "TC4: trong DeepSnow speed_scale > 1.0 (thực tế=%.2f)" % (anim.speed_scale if anim else -1.0))

	# Đóng băng ngay trong tuyết -> speed_scale == 0.0
	stalker.set_animation_frozen(true)
	_check(anim != null and is_zero_approx(anim.speed_scale), "TC4: set_animation_frozen(true) giữ speed_scale == 0.0 kể cả trong tuyết")
	stalker.set_animation_frozen(false)
	_check(anim != null and anim.speed_scale > 1.0, "TC4: set_animation_frozen(false) khôi phục speed_scale tuyết (> 1.0)")

	# Rời tuyết -> về <= 1.0
	stalker.teleport(Vector3(12.0, 0.1, -15.0), Vector3.FORWARD)
	await _f(5)
	_check(anim != null and anim.speed_scale <= 1.0, "TC4: rời DeepSnow speed_scale <= 1.0 (thực tế=%.2f)" % (anim.speed_scale if anim else -1.0))

	snow.queue_free()
	stalker.queue_free()
	await _f(2)


func _find_first_skeleton(root: Node) -> Skeleton3D:
	if root == null:
		return null
	if root is Skeleton3D:
		return root as Skeleton3D
	for child: Node in root.get_children():
		var found: Skeleton3D = _find_first_skeleton(child)
		if found != null:
			return found
	return null


func _count_visible_meshes(root: Node) -> int:
	if root == null:
		return 0
	var count: int = 0
	if root is MeshInstance3D:
		var m := root as MeshInstance3D
		if m.visible and m.mesh != null:
			count += 1
	for child: Node in root.get_children():
		count += _count_visible_meshes(child)
	return count


func _tracks_resolve(anim_player: AnimationPlayer, clip_name: StringName) -> bool:
	if anim_player == null or not anim_player.has_animation(clip_name):
		return false
	var anim: Animation = anim_player.get_animation(clip_name)
	if anim == null or anim.get_track_count() == 0:
		return false
	var root_node: Node = anim_player.get_node_or_null(anim_player.root_node)
	if root_node == null:
		return false
	for idx: int in anim.get_track_count():
		var path: NodePath = anim.track_get_path(idx)
		var node_part := NodePath(String(path).get_slice(":", 0))
		var target_node: Node = root_node.get_node_or_null(node_part)
		if target_node == null:
			print("  unresolved track node: ", path)
			return false
		if path.get_subname_count() > 0 and target_node is Skeleton3D:
			var bone_name := String(path.get_concatenated_subnames())
			if (target_node as Skeleton3D).find_bone(bone_name) < 0:
				print("  unresolved bone: ", bone_name, " in ", path)
				return false
	return true


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds, true, true).timeout


func _f(frames: int) -> void:
	for i: int in frames:
		await get_tree().physics_frame


func _check(ok: bool, label: String) -> void:
	print(("PASS " if ok else "FAIL ") + label)
	if not ok:
		_fails += 1


func _finish() -> void:
	print("RESULT fails=%d" % _fails)
	get_tree().quit(0 if _fails == 0 else 1)
