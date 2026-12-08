extends Node
## Unit test vùng băng hòa trộn nền cho FrostCaster (FrostPatch). Viết TRƯỚC khi code (TDD).
## Chạy: mở tests/ice/enemies/test_frost_patch_visual.tscn rồi F6, hoặc headless. Không ghi save thật.
##
## ===== USE CASE =====
## UC1 FrostCaster dùng FrostPatch thay cho khối hộp IceSurface cứng trong PatchPool.
## UC2 FrostPatch dùng PlaneMesh phẳng tắt bóng và ShaderMaterial hòa trộn môi trường (frost_patch_blend.gdshader).
## UC3 Đổi zone_size lệch (5.0 x 2.0 x 2.5 m) cập nhật đồng bộ cả BoxShape3D lẫn PlaneMesh, giữ mặt phẳng sát sàn.
## UC4 Đứng lên FrostPatch vẫn nhận hiệu ứng trượt IceSurface và thu hồi về pool sẽ tháo modifier khỏi Player.
##
## ===== TEST CASE =====
## TC1 (UC1)   PatchPool.scene của FrostCaster trỏ tới frost_patch.tscn (không dùng ice_surface.tscn thô).
## TC2 (UC2)   Patch lấy từ pool là IceSurface, MeshInstance3D dùng PlaneMesh, cast_shadow=OFF và ShaderMaterial frost_patch_blend.gdshader.
## TC3 (UC3)   Set zone_size = Vector3(5.0, 2.0, 2.5): BoxShape3D.size == (5, 2, 2.5), PlaneMesh.size == (5, 2.5), y trong [0.01, 0.04].
## TC4 (UC4)   Player đứng trên patch có ground_decel < base_decel; release về pool khôi phục ground_decel == base_decel.

const SANDBOX_PATH: String = "res://tests/ice/sandbox/ice_sandbox.tscn"
const CASTER_PATH: String = "res://entities/enemies/ice/frost_caster/frost_caster.tscn"
const EXPECTED_PATCH_PATH: String = "res://entities/enemies/ice/frost_caster/frost_patch/frost_patch.tscn"
const EXPECTED_SHADER_PATH: String = "res://assets/shaders/ice/frost_patch_blend.gdshader"

var _fails: int = 0
var _lv: Node
var _p: Player
var _base_stats: MovementStats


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
	_base_stats = _p.movement

	var caster_scene: PackedScene = load(CASTER_PATH) as PackedScene
	_check(caster_scene != null, "setup: tải được scene FrostCaster")
	if caster_scene == null:
		_finish()
		return

	var caster: FrostCaster = caster_scene.instantiate() as FrostCaster
	caster.position = Vector3(0.0, 0.0, -12.0)
	_lv.add_child(caster)
	await _f(3)

	# TC1: PatchPool.scene trỏ tới frost_patch.tscn
	var pool_scene: PackedScene = caster.patch_pool.scene if caster.patch_pool != null else null
	var pool_path: String = pool_scene.resource_path if pool_scene != null else ""
	_check(pool_path == EXPECTED_PATCH_PATH, "TC1: PatchPool.scene trỏ tới frost_patch.tscn (thực tế=%s)" % pool_path)

	# TC2: Acquire patch và kiểm tra PlaneMesh + shadow OFF + ShaderMaterial
	var patch: Area3D = caster.patch_pool.acquire() as Area3D
	patch.position = Vector3(0.0, 0.0, -4.0)
	await _f(2)
	_check(patch is IceSurface, "TC2: patch lấy từ pool kế thừa IceSurface")

	var mesh_node := patch.get_node_or_null(^"MeshInstance3D") as MeshInstance3D
	var plane_mesh := mesh_node.mesh as PlaneMesh if mesh_node != null else null
	_check(plane_mesh != null, "TC2: MeshInstance3D dùng PlaneMesh phẳng (không dùng BoxMesh)")
	_check(mesh_node != null and mesh_node.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, "TC2: tắt đổ bóng trên PlaneMesh")

	var mat: Material = plane_mesh.material if plane_mesh != null else null
	if mat == null and mesh_node != null:
		mat = mesh_node.get_active_material(0)
	var shader_mat := mat as ShaderMaterial
	var shader_path: String = shader_mat.shader.resource_path if shader_mat != null and shader_mat.shader != null else ""
	_check(shader_path == EXPECTED_SHADER_PATH, "TC2: dùng ShaderMaterial frost_patch_blend.gdshader (thực tế=%s)" % shader_path)

	# TC3: zone_size lệch (5.0 x 2.0 x 2.5)
	var target_size := Vector3(5.0, 2.0, 2.5)
	patch.set(&"zone_size", target_size)
	await _f(2)
	var col_node := patch.get_node_or_null(^"CollisionShape3D") as CollisionShape3D
	var box_shape := col_node.shape as BoxShape3D if col_node != null else null
	var updated_plane := mesh_node.mesh as PlaneMesh if mesh_node != null else null
	_check(box_shape != null and box_shape.size.is_equal_approx(target_size), "TC3: BoxShape3D.size khớp (5.0, 2.0, 2.5)")
	_check(updated_plane != null and updated_plane.size.is_equal_approx(Vector2(5.0, 2.5)), "TC3: PlaneMesh.size khớp (5.0, 2.5)")
	_check(mesh_node != null and mesh_node.position.y >= 0.01 and mesh_node.position.y <= 0.04, "TC3: PlaneMesh nằm nhỉnh trên sàn [0.01, 0.04] m (y=%.3f)" % (mesh_node.position.y if mesh_node else -1.0))

	# TC4: Vật lý trượt IceSurface và giải phóng về pool
	_p.teleport(Vector3(0.0, 0.1, -4.0), Vector3.FORWARD)
	await _f(4)
	_check(_p.movement.ground_decel < _base_stats.ground_decel, "TC4: đứng trên FrostPatch làm giảm ground_decel")
	caster.patch_pool.release(patch)
	await _f(3)
	_check(is_equal_approx(_p.movement.ground_decel, _base_stats.ground_decel), "TC4: release về pool khôi phục ground_decel gốc")

	caster.queue_free()
	await _f(2)
	_finish()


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
