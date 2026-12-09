class_name JarlP2SwapTetherFx
extends Node3D
## Tổ hợp hiệu ứng cho đòn Phase 2 — Vũ Điệu Đổi Chỗ Song Ảnh 5 Nhịp:
## 1) Tia băng Lam Cobalt 2 dải xoắn nối thẳng Gấu <-> Dao báo hiệu sắp hoán đổi (thuần telegraph, 0 sát thương);
## 2) Chớp Ấn cổ tự Bắc Âu 8 cánh mở đồng thời ở cả 2 đầu khoảnh khắc đổi chỗ tức thì;
## 3) Sóng chém ngang 1H Arc cách điệu 2 tầng Phase 2 (KHÔNG tạo khe sàn/gai băng, nổ băng khi chạm tường).

const SWAP_SHADER := preload("res://entities/bosses/ice/frostguard_jarl/fx/moves/phase2/blink_dagger/jarl_p2_swap_fx.gdshader")
const SEAL_SHADER := preload("res://entities/bosses/ice/frostguard_jarl/fx/moves/phase2/blink/jarl_phase2_blink_seal.gdshader")

var _beam_mesh: MeshInstance3D
var _beam_mat: ShaderMaterial
var _end_ring_a: MeshInstance3D
var _end_ring_b: MeshInstance3D
var _ring_mat: ShaderMaterial
var _mid_light: OmniLight3D
var _active: bool = false


func _ready() -> void:
	set_process(false)


## Chớp Ấn cổ tự Bắc Âu 8 cánh + ánh sáng & mảnh băng tại 1 đầu hoán đổi (gọi đồng thời cho cả vị trí cũ lẫn vị trí mới).
static func spawn_swap_portal_burst(parent: Node, ground_pos: Vector3, fx: JarlIceFx = null, radius: float = 2.85) -> void:
	if not is_instance_valid(parent):
		return
	var burst := _OneShotSwapSeal.new()
	parent.add_child(burst)
	burst.global_position = Vector3(ground_pos.x, ground_pos.y + 0.07, ground_pos.z)
	burst.play(maxf(radius, 1.6), 0.46)
	JarlSlashAftermath.spawn_anticipation_flare(parent, ground_pos + Vector3.UP * 1.4, 2.35, 0.22)
	JarlSlashAftermath.spawn_flash_light(parent, ground_pos + Vector3.UP * 1.4, 5.4, 10.0, 0.24, Color(0.18, 0.84, 1.0))
	if is_instance_valid(fx):
		fx.spawn_shatter_burst(ground_pos + Vector3.UP * 1.25, 14, 6.2, 0.88)


## Phóng 1 sóng chém ngang 1H Arc Phase 2 cách điệu 2 tầng (0 rift sàn, 0 gai mọc sàn) bay nhanh về phía Player.
static func spawn_arc_wave(
	boss: Enemy,
	fx: JarlIceFx,
	data: FrostguardJarlPhase2Data,
	origin: Vector3,
	dir: Vector3
) -> Node3D:
	if not is_instance_valid(boss) or not is_instance_valid(fx):
		return null
	var wave := _P2HorizontalArcWave.new()
	wave.name = &"JarlP2SwapArcWave"
	fx.mount_arena_hazard(boss, wave)
	wave.launch(boss, fx, data, origin, dir)
	return wave


## Hiện tia nối hoán đổi nối thẳng từ pos_a (Gấu) tới pos_b (Dao).
func show_tether(pos_a: Vector3, pos_b: Vector3) -> void:
	_ensure_meshes()
	_active = true
	visible = true
	update_tether(pos_a, pos_b, 0.0)


func update_tether(pos_a: Vector3, pos_b: Vector3, progress_u: float) -> void:
	if not _active:
		return
	var u := clampf(progress_u, 0.0, 1.0)
	var delta_v := pos_b - pos_a
	var dist := maxf(delta_v.length(), 0.25)
	var mid := (pos_a + pos_b) * 0.5
	var dir := delta_v / dist

	if is_instance_valid(_beam_mesh):
		_beam_mesh.global_position = mid
		var up_ref := Vector3.UP if absf(dir.y) < 0.94 else Vector3.FORWARD
		_beam_mesh.look_at(mid + dir, up_ref, true)
		_beam_mesh.scale = Vector3(1.0, 1.0, dist)
	if _beam_mat != null:
		_beam_mat.set_shader_parameter(&"progress", u)
		_beam_mat.set_shader_parameter(&"beam_length", dist)
		_beam_mat.set_shader_parameter(&"fade", clampf(smoothstep_f(0.0, 0.18, u) * 0.96, 0.25, 0.96))
		_beam_mat.set_shader_parameter(&"intensity", lerpf(1.22, 1.54, u))
	if is_instance_valid(_end_ring_a):
		_end_ring_a.global_position = Vector3(pos_a.x, pos_a.y - 1.15, pos_a.z)
		_end_ring_a.scale = Vector3.ONE * lerpf(1.65, 2.75, u)
		_end_ring_a.rotation.y += 0.08
	if is_instance_valid(_end_ring_b):
		_end_ring_b.global_position = Vector3(pos_b.x, maxf(pos_b.y - 1.05, 0.08), pos_b.z)
		_end_ring_b.scale = Vector3.ONE * lerpf(1.65, 2.75, u)
		_end_ring_b.rotation.y -= 0.08
	if _ring_mat != null:
		_ring_mat.set_shader_parameter(&"progress", clampf(u * 1.15, 0.0, 1.0))
		_ring_mat.set_shader_parameter(&"fade", lerpf(0.75, 0.96, u))
	if is_instance_valid(_mid_light):
		_mid_light.global_position = mid
		_mid_light.light_energy = lerpf(2.2, 4.6, u)


func hide_tether() -> void:
	_active = false
	visible = false


func force_cancel() -> void:
	_active = false
	queue_free()


func on_boss_died() -> void:
	force_cancel()


func _ensure_meshes() -> void:
	if is_instance_valid(_beam_mesh):
		return
	_beam_mat = ShaderMaterial.new()
	_beam_mat.shader = SWAP_SHADER
	_beam_mat.set_shader_parameter(&"mode", 0)
	_beam_mat.set_shader_parameter(&"progress", 0.0)
	_beam_mat.set_shader_parameter(&"fade", 0.92)
	_beam_mat.set_shader_parameter(&"intensity", 1.36)
	_beam_mat.set_shader_parameter(&"seed", randf_range(0.0, 18.0))

	_beam_mesh = MeshInstance3D.new()
	_beam_mesh.name = &"SwapTetherBeam"
	_beam_mesh.mesh = _build_cross_beam_mesh(0.88)
	_beam_mesh.material_override = _beam_mat
	_beam_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_beam_mesh.top_level = true
	add_child(_beam_mesh)

	_ring_mat = ShaderMaterial.new()
	_ring_mat.shader = SEAL_SHADER
	_ring_mat.set_shader_parameter(&"mode", 0)
	_ring_mat.set_shader_parameter(&"progress", 0.0)
	_ring_mat.set_shader_parameter(&"fade", 0.85)
	_ring_mat.set_shader_parameter(&"seed", randf_range(0.0, 14.0))

	var pm := PlaneMesh.new()
	pm.size = Vector2(2.0, 2.0)

	_end_ring_a = MeshInstance3D.new()
	_end_ring_a.mesh = pm
	_end_ring_a.material_override = _ring_mat
	_end_ring_a.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_end_ring_a.top_level = true
	add_child(_end_ring_a)

	_end_ring_b = MeshInstance3D.new()
	_end_ring_b.mesh = pm
	_end_ring_b.material_override = _ring_mat
	_end_ring_b.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_end_ring_b.top_level = true
	add_child(_end_ring_b)

	_mid_light = OmniLight3D.new()
	_mid_light.light_color = Color(0.16, 0.80, 1.0)
	_mid_light.omni_range = 10.5
	_mid_light.light_energy = 2.8
	_mid_light.shadow_enabled = false
	_mid_light.top_level = true
	add_child(_mid_light)


## Dựng 2 dải ribbon cắt chữ thập dọc trục +Z (chiều dài chuẩn hóa [-0.5 .. +0.5], scale.z = khoảng cách thực).
static func _build_cross_beam_mesh(width: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var hw := width * 0.5
	for plane_i: int in range(2):
		var v_off := Vector3(hw, 0.0, 0.0) if plane_i == 0 else Vector3(0.0, hw, 0.0)
		var p0 := Vector3(0.0, 0.0, -0.5) - v_off
		var p1 := Vector3(0.0, 0.0, 0.5) - v_off
		var p2 := Vector3(0.0, 0.0, 0.5) + v_off
		var p3 := Vector3(0.0, 0.0, -0.5) + v_off
		st.set_uv(Vector2(0.0, 0.0)); st.add_vertex(p0)
		st.set_uv(Vector2(1.0, 0.0)); st.add_vertex(p1)
		st.set_uv(Vector2(1.0, 1.0)); st.add_vertex(p2)
		st.set_uv(Vector2(0.0, 0.0)); st.add_vertex(p0)
		st.set_uv(Vector2(1.0, 1.0)); st.add_vertex(p2)
		st.set_uv(Vector2(0.0, 1.0)); st.add_vertex(p3)
	st.generate_normals()
	return st.commit()


static func smoothstep_f(e0: float, e1: float, x: float) -> float:
	var t := clampf((x - e0) / maxf(e1 - e0, 0.0001), 0.0, 1.0)
	return t * t * (3.0 - 2.0 * t)


# ---------- Ấn cổ tự 8 cánh bùng mở 1 nhịp tại 2 đầu lúc đổi chỗ ----------

class _OneShotSwapSeal extends Node3D:
	var _mi: MeshInstance3D
	var _mat: ShaderMaterial
	var _elapsed: float = 0.0
	var _dur: float = 0.45

	func play(radius: float, duration: float) -> void:
		_dur = maxf(duration, 0.14)
		_mi = MeshInstance3D.new()
		var pm := PlaneMesh.new()
		pm.size = Vector2(radius * 2.0, radius * 2.0)
		_mi.mesh = pm
		_mat = ShaderMaterial.new()
		_mat.shader = JarlP2SwapTetherFx.SEAL_SHADER
		_mat.set_shader_parameter(&"mode", 0)
		_mat.set_shader_parameter(&"progress", 0.0)
		_mat.set_shader_parameter(&"fade", 1.0)
		_mat.set_shader_parameter(&"seed", randf_range(0.0, 16.0))
		_mi.material_override = _mat
		_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(_mi)

	func _process(delta: float) -> void:
		_elapsed += delta
		var u := clampf(_elapsed / _dur, 0.0, 1.0)
		if _mat != null:
			_mat.set_shader_parameter(&"progress", clampf(u * 1.45, 0.0, 1.0))
			_mat.set_shader_parameter(&"fade", 1.0 - JarlP2SwapTetherFx.smoothstep_f(0.45, 1.0, u))
		if is_instance_valid(_mi):
			_mi.rotation.y += delta * 2.6
		if u >= 1.0:
			queue_free()


# ---------- Sóng chém ngang 1H Arc cách điệu 2 tầng Phase 2 (KHÔNG tạo khe sàn / gai băng) ----------

class _P2HorizontalArcWave extends Node3D:
	const FADE_OUT_TIME: float = 0.16

	var _boss: Enemy
	var _fx: JarlIceFx
	var _data: FrostguardJarlPhase2Data
	var _dir: Vector3 = Vector3.BACK
	var _traveled: float = 0.0
	var _fading: bool = false
	var _fade_t: float = 0.0
	var _hits: Array[HurtboxComponent] = []

	var _l1_mat: ShaderMaterial
	var _l2_mat: ShaderMaterial
	var _light: OmniLight3D
	var _box := BoxShape3D.new()
	var _shape_query := PhysicsShapeQueryParameters3D.new()
	var _ray := PhysicsRayQueryParameters3D.new()

	func launch(boss: Enemy, fx: JarlIceFx, data: FrostguardJarlPhase2Data, origin: Vector3, dir: Vector3) -> void:
		_boss = boss
		_fx = fx
		_data = data
		_dir = Vector3(dir.x, 0.0, dir.z).normalized()
		if _dir.is_zero_approx():
			_dir = Vector3.BACK
		global_position = Vector3(origin.x, origin.y + 1.08, origin.z)
		rotation.y = atan2(_dir.x, _dir.z)

		_ray.collision_mask = JarlIceFx.LAYER_WORLD
		_ray.collide_with_areas = false
		_ray.collide_with_bodies = true
		_shape_query.shape = _box
		_shape_query.collision_mask = JarlIceFx.LAYER_PLAYER_HURTBOX
		_shape_query.collide_with_areas = true
		_shape_query.collide_with_bodies = false

		_build_visuals()

	func force_cancel() -> void:
		set_physics_process(false)
		queue_free()

	func on_boss_died() -> void:
		force_cancel()

	func _build_visuals() -> void:
		var w := clampf(_data.swap_arc_width, 1.8, 10.0)
		var seed_v := randf_range(0.0, 20.0)
		var mesh_main := _build_crescent_mesh(w, 2.35, 0.18)

		_l1_mat = ShaderMaterial.new()
		_l1_mat.shader = JarlP2SwapTetherFx.SWAP_SHADER
		_l1_mat.set_shader_parameter(&"mode", 3)
		_l1_mat.set_shader_parameter(&"layer_role", 0.0)
		_l1_mat.set_shader_parameter(&"fade", 1.0)
		_l1_mat.set_shader_parameter(&"intensity", 1.44)
		_l1_mat.set_shader_parameter(&"seed", seed_v)

		var mi1 := MeshInstance3D.new()
		mi1.mesh = mesh_main
		mi1.material_override = _l1_mat
		mi1.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi1)

		_l2_mat = ShaderMaterial.new()
		_l2_mat.shader = JarlP2SwapTetherFx.SWAP_SHADER
		_l2_mat.set_shader_parameter(&"mode", 3)
		_l2_mat.set_shader_parameter(&"layer_role", 1.0)
		_l2_mat.set_shader_parameter(&"fade", 0.90)
		_l2_mat.set_shader_parameter(&"intensity", 1.24)
		_l2_mat.set_shader_parameter(&"seed", seed_v + 6.4)

		var mi2 := MeshInstance3D.new()
		mi2.mesh = _build_crescent_mesh(w * 1.22, 3.15, 0.24)
		mi2.material_override = _l2_mat
		mi2.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi2.position = Vector3(0.0, -0.05, -0.22)
		add_child(mi2)

		_light = OmniLight3D.new()
		_light.light_color = Color(0.20, 0.84, 1.0)
		_light.omni_range = 7.8
		_light.light_energy = 3.0
		_light.shadow_enabled = false
		add_child(_light)

	func _physics_process(delta: float) -> void:
		if _fading:
			_fade_t += delta
			var fu := clampf(_fade_t / FADE_OUT_TIME, 0.0, 1.0)
			if _l1_mat != null:
				_l1_mat.set_shader_parameter(&"fade", 1.0 - fu)
			if _l2_mat != null:
				_l2_mat.set_shader_parameter(&"fade", (1.0 - fu) * 0.85)
			if is_instance_valid(_light):
				_light.light_energy = lerpf(3.0, 0.0, fu)
			scale = Vector3(lerpf(1.0, 1.18, fu), 1.0, lerpf(1.0, 0.35, fu))
			if fu >= 1.0:
				set_physics_process(false)
				queue_free()
			return

		var step := maxf(_data.swap_arc_speed, 6.0) * delta
		var next_p := global_position + _dir * step
		var space := get_world_3d().direct_space_state
		_ray.from = global_position
		_ray.to = next_p + _dir * 0.45
		var wall := space.intersect_ray(_ray)
		var hit_wall := not wall.is_empty()
		var wall_n := -_dir
		if hit_wall:
			next_p = wall["position"]
			wall_n = wall["normal"]
			step = global_position.distance_to(next_p)

		_sweep_damage(space, global_position, next_p)
		global_position = next_p
		_traveled += step

		if hit_wall or _traveled >= maxf(_data.swap_arc_max_distance, 6.0):
			if hit_wall and is_instance_valid(_fx):
				var host: Node = get_parent() if get_parent() != null else self
				JarlSlashAftermath.spawn_wall_ice_splash(host, global_position - Vector3.UP * 0.35, wall_n, 2.1, _fx)
			_fading = true
			_fade_t = 0.0

	func _sweep_damage(space: PhysicsDirectSpaceState3D, from_p: Vector3, to_p: Vector3) -> void:
		var seg_len := from_p.distance_to(to_p)
		_box.size = Vector3(maxf(_data.swap_arc_width * 0.92, 1.5), 2.1, maxf(seg_len + 1.1, 1.2))
		var mid := (from_p + to_p) * 0.5
		_shape_query.transform = Transform3D(Basis(Vector3.UP, rotation.y), mid)
		for hit: Dictionary in space.intersect_shape(_shape_query, 6):
			var hb := hit["collider"] as HurtboxComponent
			if hb != null and hb.owner is Player and not hb in _hits:
				_hits.append(hb)
				var src: Node = _boss if is_instance_valid(_boss) else null
				var info := DamageInfo.new(_data.swap_arc_damage, DamageInfo.Type.ICE, _dir * _data.swap_arc_knockback, src)
				info.direction = _dir
				hb.receive_hit(info)
				if is_instance_valid(_fx):
					_fx.spawn_directional_shatter(mid, _dir, 10, 8.2, 0.90)

	static func _build_crescent_mesh(width: float, depth: float, tilt_y: float) -> ArrayMesh:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		const SEGS: int = 20
		var hw := width * 0.5
		for i: int in range(SEGS):
			var u0 := float(i) / float(SEGS)
			var u1 := float(i + 1) / float(SEGS)
			var a0 := lerpf(-1.0, 1.0, u0)
			var a1 := lerpf(-1.0, 1.0, u1)
			var arch0 := 1.0 - a0 * a0
			var arch1 := 1.0 - a1 * a1
			# Mép cắt ngoài (UV.y = 1.0) vồng về +Z, bụng sau (UV.y = 0.0) lùi về -Z tạo dáng lưỡi liềm sắc bén.
			var out0 := Vector3(a0 * hw, tilt_y * (a0), arch0 * depth * 0.65)
			var out1 := Vector3(a1 * hw, tilt_y * (a1), arch1 * depth * 0.65)
			var in0 := Vector3(a0 * hw * 0.88, -tilt_y * 0.35 * a0, arch0 * depth * 0.65 - (0.28 + 0.72 * arch0) * depth)
			var in1 := Vector3(a1 * hw * 0.88, -tilt_y * 0.35 * a1, arch1 * depth * 0.65 - (0.28 + 0.72 * arch1) * depth)
			st.set_uv(Vector2(u0, 0.0)); st.add_vertex(in0)
			st.set_uv(Vector2(u1, 0.0)); st.add_vertex(in1)
			st.set_uv(Vector2(u1, 1.0)); st.add_vertex(out1)
			st.set_uv(Vector2(u0, 0.0)); st.add_vertex(in0)
			st.set_uv(Vector2(u1, 1.0)); st.add_vertex(out1)
			st.set_uv(Vector2(u0, 1.0)); st.add_vertex(out0)
		st.generate_normals()
		return st.commit()
