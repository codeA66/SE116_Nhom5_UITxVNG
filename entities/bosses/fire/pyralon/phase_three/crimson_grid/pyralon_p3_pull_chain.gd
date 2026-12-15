class_name PyralonP3PullChain
extends Node3D
## Xích lửa cổng không gian Đòn 2 Phase 3:
## Mở cổng lửa trên cao bên cạnh Pyralon -> bắn xích siêu nhanh không né được (0 sát thương) ->
## kéo player về chính giữa đấu trường & trói cứng (kể cả rướng đánh thường) cho đến khi đủ 8 cạnh lông đỏ + tường lửa xong.

enum Stage { OFF, PORTAL_OPEN, CHAIN_FIRE, PULL_CENTER, HOLD_LOCK, RELEASE_FADE }

const RIFT_SHADER := preload("res://entities/bosses/fire/pyralon/combat/pyralon_rift_chain.gdshader")
const BIND_LOCK_DURATION_GUARD := 24.0

var stage: Stage = Stage.OFF
var bound_player: Player

var _actor: Pyralon
var _target: Node3D
var _center_pos: Vector3 = Vector3.ZERO
var _portal_pos: Vector3 = Vector3.ZERO
var _chain_speed: float = 82.0
var _pull_speed: float = 32.0
var _chain_tip: Vector3 = Vector3.ZERO
var _age: float = 0.0

var _portal_mesh: MeshInstance3D
var _chain_mesh: MeshInstance3D
var _bind_mesh: MeshInstance3D
var _portal_mat: ShaderMaterial
var _chain_mat: ShaderMaterial
var _bind_mat: ShaderMaterial


func _ready() -> void:
	top_level = true
	var geos := PyralonRiftChain.get_shared_meshes(self)
	_portal_mesh = _make_layer(geos["portal"] as Mesh, 1)
	_portal_mat = _portal_mesh.material_override as ShaderMaterial
	_chain_mesh = _make_layer(geos["chain"] as Mesh, 2)
	_chain_mat = _chain_mesh.material_override as ShaderMaterial
	_bind_mesh = _make_layer(geos["bind"] as Mesh, 3)
	_bind_mat = _bind_mesh.material_override as ShaderMaterial
	cancel()


func _exit_tree() -> void:
	_unlock_player()


func launch(actor: Pyralon, portal_origin: Vector3, target: Node3D, center_pos: Vector3, chain_speed: float, pull_speed: float) -> void:
	cancel()
	_actor = actor
	_target = target
	_center_pos = center_pos
	_portal_pos = portal_origin
	_chain_speed = maxf(chain_speed, 24.0)
	_pull_speed = maxf(pull_speed, 12.0)
	_age = 0.0

	var to_target := ((target.global_position if is_instance_valid(target) else center_pos) - _portal_pos)
	var flat_dir := to_target.slide(Vector3.UP)
	var look_dir := flat_dir.normalized() if flat_dir.length_squared() > 0.01 else Vector3.BACK
	var right := Vector3.UP.cross(look_dir).normalized()
	_portal_mesh.global_transform = Transform3D(Basis(right * 1.15, Vector3.UP * 1.45, look_dir), _portal_pos)
	_portal_mat.set_shader_parameter(&"open_t", 0.05)
	_portal_mesh.show()
	stage = Stage.PORTAL_OPEN
	set_physics_process(true)
	if _actor != null:
		_actor.play_sfx_at(&"vertical_slash_rift", _portal_pos, -1.0, 1.08, 0.0, false)


func is_holding_at_center() -> bool:
	return stage == Stage.HOLD_LOCK


func release() -> void:
	_unlock_player()
	if stage == Stage.OFF or stage == Stage.RELEASE_FADE:
		return
	stage = Stage.RELEASE_FADE
	_age = 0.0


func cancel() -> void:
	_unlock_player()
	stage = Stage.OFF
	_target = null
	if is_instance_valid(_portal_mesh):
		_portal_mesh.hide()
		_chain_mesh.hide()
		_bind_mesh.hide()
	set_physics_process(false)


func _physics_process(delta: float) -> void:
	_age += delta
	match stage:
		Stage.PORTAL_OPEN:
			var p_dur := 0.16
			_portal_mat.set_shader_parameter(&"open_t", clampf(_age / p_dur, 0.05, 1.0))
			if _age >= p_dur:
				_begin_chain_fire()
		Stage.CHAIN_FIRE:
			_step_chain_fire(delta)
		Stage.PULL_CENTER:
			_step_pull_center(delta)
		Stage.HOLD_LOCK:
			_step_hold_lock()
		Stage.RELEASE_FADE:
			var f_dur := 0.32
			var u := clampf(_age / f_dur, 0.0, 1.0)
			_chain_mat.set_shader_parameter(&"fade_t", u)
			_bind_mat.set_shader_parameter(&"fade_t", u)
			_portal_mat.set_shader_parameter(&"open_t", 1.0 - u)
			if u >= 1.0:
				cancel()


func _begin_chain_fire() -> void:
	stage = Stage.CHAIN_FIRE
	_age = 0.0
	_chain_tip = _portal_pos
	_chain_mat.set_shader_parameter(&"fade_t", 0.0)
	_chain_mesh.show()
	if _actor != null:
		_actor.play_sfx_at(&"chain_launch_bind", _portal_pos, 0.0, 1.06, 0.0, false)


func _step_chain_fire(delta: float) -> void:
	var p := _target as Player
	if not is_instance_valid(p):
		stage = Stage.HOLD_LOCK
		_chain_mesh.hide()
		return
	var goal := p.global_position + Vector3.UP * 0.92
	var step := _chain_speed * delta
	# Tự động bám sát đích để không thể né khỏi xích khởi động của Đòn 2 (0 sát thương).
	if _chain_tip.distance_to(goal) <= maxf(step, 1.15) or _age >= 0.40:
		_chain_tip = goal
		_update_chain_visual(_portal_pos, _chain_tip)
		_lock_player(p)
		stage = Stage.PULL_CENTER
		_age = 0.0
		return
	_chain_tip = _chain_tip.move_toward(goal, step)
	_update_chain_visual(_portal_pos, _chain_tip)


func _step_pull_center(delta: float) -> void:
	if not is_instance_valid(bound_player):
		stage = Stage.HOLD_LOCK
		return
	_enforce_lock(bound_player)
	var flat_pos := Vector3(bound_player.global_position.x, _center_pos.y, bound_player.global_position.z)
	var goal := Vector3(_center_pos.x, _center_pos.y, _center_pos.z)
	var dist := flat_pos.distance_to(goal)
	var step := _pull_speed * delta
	if dist <= maxf(step, 0.22) or _age >= 2.2:
		bound_player.global_position = goal
		bound_player.reset_physics_interpolation()
		bound_player.velocity = Vector3.ZERO
		stage = Stage.HOLD_LOCK
		_age = 0.0
	else:
		var next_pos := flat_pos.move_toward(goal, step)
		bound_player.global_position = next_pos
		bound_player.reset_physics_interpolation()
		bound_player.velocity = Vector3.ZERO
	_sync_bind_and_chain()


func _step_hold_lock() -> void:
	if is_instance_valid(bound_player):
		_enforce_lock(bound_player)
		bound_player.global_position.x = _center_pos.x
		bound_player.global_position.z = _center_pos.z
		bound_player.velocity = Vector3.ZERO
		_sync_bind_and_chain()
	if _age >= BIND_LOCK_DURATION_GUARD:
		release()


func _lock_player(p: Player) -> void:
	bound_player = p
	p.set_root_locked(self, true)
	p.velocity = Vector3.ZERO
	if p.wind_receiver != null:
		p.wind_receiver.clear_push()
	_bind_mat.set_shader_parameter(&"open_t", 1.0)
	_bind_mat.set_shader_parameter(&"fade_t", 0.0)
	_sync_bind_and_chain()
	_bind_mesh.show()
	CombatFx.spawn_hit(p.global_position + Vector3.UP * 0.9, Vector3.UP, Color("#ff6a22"), 0.55)
	ScreenShake.add_trauma_at(0.28, p.global_position, 8.0, 20.0)


func _enforce_lock(p: Player) -> void:
	if not p.root_locked():
		p.set_root_locked(self, true)
	p.velocity.x = 0.0
	p.velocity.z = 0.0


func _unlock_player() -> void:
	if is_instance_valid(bound_player):
		bound_player.set_root_locked(self, false)
	bound_player = null


func _sync_bind_and_chain() -> void:
	if not is_instance_valid(bound_player):
		return
	var chest := bound_player.global_position + Vector3.UP * 0.92
	_bind_mesh.global_transform = Transform3D(Basis.IDENTITY.scaled(Vector3(0.72, 0.72, 0.72)), chest)
	_update_chain_visual(_portal_pos, chest)


func _update_chain_visual(from: Vector3, to: Vector3) -> void:
	var vec := to - from
	var length := maxf(vec.length(), 0.08)
	var up_dir := vec / length
	var side := Vector3.UP.cross(up_dir)
	if side.length_squared() < 0.001:
		side = Vector3.RIGHT
	side = side.normalized()
	var fwd := up_dir.cross(side).normalized()
	_chain_mesh.global_transform = Transform3D(Basis(side, up_dir * length, fwd), from)
	_chain_mat.set_shader_parameter(&"chain_len", length)


func _make_layer(mesh: Mesh, kind: int) -> MeshInstance3D:
	var mat := ShaderMaterial.new()
	mat.shader = RIFT_SHADER
	mat.set_shader_parameter(&"kind", kind)
	mat.set_shader_parameter(&"open_t", 1.0)
	mat.set_shader_parameter(&"fade_t", 0.0)
	mat.set_shader_parameter(&"chain_len", 1.0)
	var mi := MeshInstance3D.new()
	mi.top_level = true
	mi.mesh = mesh
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.extra_cull_margin = 6.0
	mi.hide()
	add_child(mi)
	return mi
