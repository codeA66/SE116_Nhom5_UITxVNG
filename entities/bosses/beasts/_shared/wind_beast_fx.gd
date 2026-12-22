class_name WindBeastFx
extends Node3D
## Hệ thống VFX và truy vấn sát thương gió dùng chung cho các Mini-Boss Gió (Tê Giác & Gấu):
## - Cảnh báo mặt đất rõ ràng (tròn / làn lao thẳng / quạt chém)
## - Lưỡi gió hình trăng khuyết bay thẳng (chặn bởi tường, trúng 1 lần mỗi mục tiêu)
## - Vòng sóng bão đồng tâm giãn nở (có thể nhảy qua hoặc dash xuyên)
## - Vụ nổ mây / mảnh gió lan tỏa khi đập đất hoặc đâm tường

const LAYER_WORLD: int = 1
const LAYER_PLAYER_HURTBOX: int = 2

const TELEGRAPH_SHADER: Shader = preload("res://entities/bosses/beasts/_shared/shaders/wind_telegraph.gdshader")
const WAVE_SHADER: Shader = preload("res://entities/bosses/beasts/_shared/shaders/wind_wave.gdshader")


class ActiveWave:
	var node: MeshInstance3D
	var material: ShaderMaterial
	var origin: Vector3
	var pos: Vector3
	var dir: Vector3
	var speed: float
	var max_dist: float
	var traveled: float
	var width: float
	var height: float
	var damage: int
	var knockback: float
	var hit_ids: Array[int] = []


class ActiveRing:
	var node: MeshInstance3D
	var material: ShaderMaterial
	var origin: Vector3
	var radius: float
	var max_radius: float
	var speed: float
	var thickness: float
	var height: float
	var damage: int
	var knockback: float
	var damage_max_radius: float = -1.0
	var hit_band_half: float = 0.35
	var hit_ids: Array[int] = []


class ActiveBurst:
	var root: Node3D
	var puffs: Array[MeshInstance3D] = []
	var dirs: Array[Vector3] = []
	var mat: StandardMaterial3D
	var elapsed: float
	var duration: float
	var speed: float
	var start_scale: float


var _owner_boss: Enemy
var _telegraph: MeshInstance3D
var _telegraph_mat: ShaderMaterial

var _crescent_mesh: ArrayMesh
var _ring_mesh: ArrayMesh
var _puff_mesh: SphereMesh
var _shard_mesh: ArrayMesh

var _waves: Array[ActiveWave] = []
var _rings: Array[ActiveRing] = []
var _bursts: Array[ActiveBurst] = []

var _shape_query := PhysicsShapeQueryParameters3D.new()
var _sphere_shape := SphereShape3D.new()
var _box_shape := BoxShape3D.new()
var _ray_query := PhysicsRayQueryParameters3D.new()


func setup(owner_boss: Enemy) -> void:
	_owner_boss = owner_boss
	top_level = true
	global_transform = Transform3D.IDENTITY

	_shape_query.collision_mask = LAYER_PLAYER_HURTBOX
	_shape_query.collide_with_areas = true
	_shape_query.collide_with_bodies = false
	_ray_query.collision_mask = LAYER_WORLD
	_ray_query.collide_with_areas = false
	_ray_query.collide_with_bodies = true

	_crescent_mesh = _build_crescent_mesh()
	_ring_mesh = _build_ring_mesh()
	_shard_mesh = _build_wind_shard_mesh()
	_puff_mesh = SphereMesh.new()
	_puff_mesh.radius = 0.45
	_puff_mesh.height = 0.62
	_puff_mesh.radial_segments = 6
	_puff_mesh.rings = 3

	_build_telegraph_mesh()
	set_physics_process(false)


func _exit_tree() -> void:
	clear_all()


func clear_all() -> void:
	hide_telegraph()
	for w: ActiveWave in _waves:
		if is_instance_valid(w.node):
			w.node.queue_free()
	_waves.clear()
	for r: ActiveRing in _rings:
		if is_instance_valid(r.node):
			r.node.queue_free()
	_rings.clear()
	for b: ActiveBurst in _bursts:
		if is_instance_valid(b.root):
			b.root.queue_free()
	_bursts.clear()
	set_physics_process(false)


func show_telegraph_circle(center: Vector3, radius: float, core: Color, rim: Color) -> void:
	_telegraph_mat.set_shader_parameter(&"shape_mode", 0)
	_telegraph_mat.set_shader_parameter(&"fill_progress", 0.0)
	_telegraph_mat.set_shader_parameter(&"color_core", core)
	_telegraph_mat.set_shader_parameter(&"color_rim", rim)
	_telegraph_mat.set_shader_parameter(&"opacity", 0.88)
	_telegraph.global_position = Vector3(center.x, center.y + 0.045, center.z)
	_telegraph.rotation = Vector3.ZERO
	_telegraph.scale = Vector3(radius * 2.0, 1.0, radius * 2.0)
	_telegraph.show()


func show_telegraph_lane(origin: Vector3, dir: Vector3, width: float, length: float, core: Color, rim: Color) -> void:
	var flat := Vector3(dir.x, 0.0, dir.z)
	if flat.length_squared() < 0.0001:
		flat = Vector3.BACK
	flat = flat.normalized()
	_telegraph_mat.set_shader_parameter(&"shape_mode", 1)
	_telegraph_mat.set_shader_parameter(&"fill_progress", 0.0)
	_telegraph_mat.set_shader_parameter(&"color_core", core)
	_telegraph_mat.set_shader_parameter(&"color_rim", rim)
	_telegraph_mat.set_shader_parameter(&"opacity", 0.90)
	var center := origin + flat * (length * 0.5)
	_telegraph.global_position = Vector3(center.x, origin.y + 0.045, center.z)
	# PlaneMesh có UV.y = 0 ở cạnh -Z và UV.y = 1 ở cạnh +Z -> xoay theo hướng flat để làn chạy tiến về trước!
	_telegraph.rotation = Vector3(0.0, atan2(flat.x, flat.z), 0.0)
	_telegraph.scale = Vector3(width, 1.0, length)
	_telegraph.show()


func show_telegraph_arc(origin: Vector3, dir: Vector3, radius: float, arc_degrees: float, core: Color, rim: Color) -> void:
	var flat := Vector3(dir.x, 0.0, dir.z)
	if flat.length_squared() < 0.0001:
		flat = Vector3.BACK
	flat = flat.normalized()
	_telegraph_mat.set_shader_parameter(&"shape_mode", 2)
	_telegraph_mat.set_shader_parameter(&"fill_progress", 0.0)
	_telegraph_mat.set_shader_parameter(&"arc_half_rad", deg_to_rad(clampf(arc_degrees * 0.5, 10.0, 170.0)))
	_telegraph_mat.set_shader_parameter(&"color_core", core)
	_telegraph_mat.set_shader_parameter(&"color_rim", rim)
	_telegraph_mat.set_shader_parameter(&"opacity", 0.88)
	var center := origin + flat * (radius * 0.46)
	_telegraph.global_position = Vector3(center.x, origin.y + 0.045, center.z)
	_telegraph.rotation = Vector3(0.0, atan2(flat.x, flat.z), 0.0)
	_telegraph.scale = Vector3(radius * 1.15, 1.0, radius * 1.08)
	_telegraph.show()


func set_telegraph_progress(progress: float) -> void:
	if _telegraph.visible:
		_telegraph_mat.set_shader_parameter(&"fill_progress", clampf(progress, 0.0, 1.0))


func hide_telegraph() -> void:
	if is_instance_valid(_telegraph):
		_telegraph.hide()


func spawn_crescent_wave(origin: Vector3, dir: Vector3, speed: float, max_dist: float,
		width: float, height: float, damage: int, knockback: float,
		primary: Color, secondary: Color, tilt_rad: float = 0.0) -> void:
	var flat := Vector3(dir.x, 0.0, dir.z)
	if flat.length_squared() < 0.0001:
		flat = Vector3.BACK
	flat = flat.normalized()

	var mat := ShaderMaterial.new()
	mat.shader = WAVE_SHADER
	mat.set_shader_parameter(&"color_primary", primary)
	mat.set_shader_parameter(&"color_core", secondary)
	mat.set_shader_parameter(&"scroll_speed", 5.2)
	mat.set_shader_parameter(&"fade", 1.0)
	mat.set_shader_parameter(&"glow_energy", 2.15)

	var mesh_node := MeshInstance3D.new()
	mesh_node.mesh = _crescent_mesh
	mesh_node.material_override = mat
	mesh_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mesh_node)
	mesh_node.global_position = origin
	mesh_node.rotation = Vector3(0.0, atan2(flat.x, flat.z), tilt_rad)
	mesh_node.scale = Vector3(width, height, width * 0.74)

	var w := ActiveWave.new()
	w.node = mesh_node
	w.material = mat
	w.origin = origin
	w.pos = origin
	w.dir = flat
	w.speed = maxf(speed, 1.0)
	w.max_dist = maxf(max_dist, 2.0)
	w.width = width
	w.height = height
	w.damage = damage
	w.knockback = knockback
	_waves.append(w)
	set_physics_process(true)


func has_active_damaging_ring() -> bool:
	for r: ActiveRing in _rings:
		if r.damage > 0:
			return true
	return false


func get_crescent_mesh() -> ArrayMesh:
	return _crescent_mesh


func spawn_shockwave_ring(origin: Vector3, start_radius: float, max_radius: float, speed: float,
		thickness: float, height: float, damage: int, knockback: float,
		primary: Color, secondary: Color, orientation: Basis = Basis.IDENTITY,
		damage_max_radius: float = -1.0, hit_band_ratio: float = 0.34) -> void:
	var mat := ShaderMaterial.new()
	mat.shader = WAVE_SHADER
	mat.set_shader_parameter(&"color_primary", primary)
	mat.set_shader_parameter(&"color_core", secondary)
	mat.set_shader_parameter(&"scroll_speed", 2.8)
	mat.set_shader_parameter(&"fade", 1.0)
	mat.set_shader_parameter(&"glow_energy", 1.70)

	var mesh_node := MeshInstance3D.new()
	mesh_node.mesh = _ring_mesh
	mesh_node.material_override = mat
	mesh_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mesh_node)
	mesh_node.global_basis = orientation
	mesh_node.global_position = origin if orientation != Basis.IDENTITY else Vector3(origin.x, origin.y + 0.06, origin.z)
	mesh_node.scale = Vector3(start_radius, height, start_radius)

	var r := ActiveRing.new()
	r.node = mesh_node
	r.material = mat
	r.origin = origin
	r.radius = start_radius
	r.max_radius = maxf(max_radius, start_radius + 1.0)
	r.speed = maxf(speed, 1.0)
	r.thickness = maxf(thickness, 0.35)
	r.height = maxf(height, 0.45)
	r.damage = damage
	r.knockback = knockback
	r.damage_max_radius = damage_max_radius
	# Dải hitbox mỏng hơn visual giúp lướt xuyên và né sát mép công bằng hơn.
	r.hit_band_half = maxf(r.thickness * clampf(hit_band_ratio, 0.16, 0.55), 0.26)
	_rings.append(r)
	set_physics_process(true)


## Vụ nổ gió hoàn toàn không gây sát thương tại điểm tiếp xúc tường / vật cản.
func spawn_wall_impact_explosion(hit_pos: Vector3, hit_normal: Vector3,
		primary: Color, secondary: Color) -> void:
	var n := hit_normal.normalized() if hit_normal.length_squared() > 0.0001 else Vector3.BACK
	var up_ref := Vector3.UP if absf(n.dot(Vector3.UP)) < 0.92 else Vector3.FORWARD
	var x_axis := up_ref.cross(n).normalized()
	var z_axis := n.cross(x_axis).normalized()
	# Trục +Y của vòng sóng hướng thẳng theo pháp tuyến tường để vòng gió bung áp sát mặt tường.
	var wall_basis := Basis(x_axis, n, z_axis).orthonormalized()
	var surface_pos := hit_pos + n * 0.14
	spawn_shockwave_ring(surface_pos, 0.50, 4.1, 14.5, 0.58, 0.72, 0, 0.0, primary, secondary, wall_basis)
	spawn_shockwave_ring(surface_pos + n * 0.18, 0.30, 2.7, 11.0, 0.42, 0.52, 0, 0.0, secondary, primary, wall_basis)
	# Vòng gió phụ lan sát sàn ngay chân tường để góc nhìn chéo từ trên xuống đọc rõ tác động.
	var ground_pos := Vector3(surface_pos.x, maxf(_owner_boss.global_position.y, hit_pos.y - 1.0), surface_pos.z)
	spawn_shockwave_ring(ground_pos, 0.60, 4.2, 13.0, 0.62, 0.65, 0, 0.0, primary, secondary)
	# Các lưỡi mảnh gió sắc văng tỏa ra theo mặt tường và bật ngược lại, không dùng khối cầu thô.
	spawn_wind_shard_burst(surface_pos, n, 14, 11.5, 0.42, secondary, 1.05, 1.55)
	spawn_wind_shard_burst(surface_pos, n, 10, 7.2, 0.50, primary, 1.25, 1.25)


func spawn_wind_shard_burst(origin: Vector3, normal: Vector3, shard_count: int, speed: float, duration: float,
		color: Color, shard_scale: float = 1.0, emission_energy: float = 1.4) -> void:
	var holder := Node3D.new()
	add_child(holder)
	holder.global_position = origin

	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.albedo_color = Color(color.r * emission_energy, color.g * emission_energy, color.b * emission_energy, 0.88)

	var n := normal.normalized() if normal.length_squared() > 0.0001 else Vector3.UP
	var ref := Vector3.UP if absf(n.dot(Vector3.UP)) < 0.92 else Vector3.RIGHT
	var t1 := ref.cross(n).normalized()
	var t2 := n.cross(t1).normalized()

	var b := ActiveBurst.new()
	b.root = holder
	b.mat = mat
	b.duration = maxf(duration, 0.15)
	b.speed = speed
	b.start_scale = shard_scale
	var count := maxi(shard_count, 6)
	for i: int in count:
		var ang := TAU * float(i) / float(count)
		var fan := (t1 * cos(ang) + t2 * sin(ang))
		var out_dir := (n * (0.38 + 0.34 * float(i % 2)) + fan * (0.78 + 0.25 * float((i + 1) % 2))).normalized()
		var shard := MeshInstance3D.new()
		shard.mesh = _shard_mesh
		shard.material_override = mat
		shard.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var up_dir := Vector3.UP if absf(out_dir.dot(Vector3.UP)) < 0.95 else Vector3.RIGHT
		shard.basis = Basis.looking_at(out_dir, up_dir)
		shard.scale = Vector3.ONE * shard_scale
		holder.add_child(shard)
		b.puffs.append(shard)
		b.dirs.append(out_dir)
	_bursts.append(b)
	set_physics_process(true)


func spawn_impact_burst(origin: Vector3, puff_count: int, speed: float, duration: float,
		color: Color, puff_scale: float = 1.0, emission_energy: float = 0.85) -> void:
	var holder := Node3D.new()
	add_child(holder)
	holder.global_position = Vector3(origin.x, origin.y + 0.28, origin.z)

	var mat := StandardMaterial3D.new()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(color.r, color.g, color.b, 0.88)
	mat.emission_enabled = true
	mat.emission = color
	mat.emission_energy_multiplier = emission_energy
	mat.roughness = 0.78

	var b := ActiveBurst.new()
	b.root = holder
	b.mat = mat
	b.duration = maxf(duration, 0.15)
	b.speed = speed
	b.start_scale = puff_scale
	var count := maxi(puff_count, 4)
	for i: int in count:
		var ang := TAU * float(i) / float(count)
		var puff := MeshInstance3D.new()
		puff.mesh = _puff_mesh
		puff.material_override = mat
		puff.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		puff.scale = Vector3.ONE * puff_scale
		holder.add_child(puff)
		b.puffs.append(puff)
		b.dirs.append(Vector3(cos(ang), 0.18 + 0.12 * float(i % 2), sin(ang)).normalized())
	_bursts.append(b)
	set_physics_process(true)


func deal_radial_damage(origin: Vector3, radius: float, height: float, damage: int, knockback: float) -> bool:
	if not is_inside_tree():
		return false
	var space := get_world_3d().direct_space_state
	_sphere_shape.radius = maxf(radius, 0.5)
	_shape_query.shape = _sphere_shape
	_shape_query.transform = Transform3D(Basis.IDENTITY, Vector3(origin.x, origin.y + height * 0.5, origin.z))
	var hits := space.intersect_shape(_shape_query, 8)
	var applied := false
	for entry: Dictionary in hits:
		var hurtbox := entry.get("collider") as HurtboxComponent
		if hurtbox == null:
			continue
		var delta_vec := hurtbox.global_position - origin
		var flat_dist := Vector2(delta_vec.x, delta_vec.z).length()
		if flat_dist > radius or delta_vec.y > height + 0.35:
			continue
		var push_dir := Vector3(delta_vec.x, 0.0, delta_vec.z)
		push_dir = push_dir.normalized() if push_dir.length_squared() > 0.001 else Vector3.BACK
		if _apply_wind_hit(hurtbox, damage, push_dir, knockback):
			applied = true
	return applied


func _physics_process(delta: float) -> void:
	if not is_inside_tree():
		return
	var space := get_world_3d().direct_space_state
	_step_waves(delta, space)
	_step_rings(delta, space)
	_step_bursts(delta)
	if _waves.is_empty() and _rings.is_empty() and _bursts.is_empty():
		set_physics_process(false)


func _step_waves(delta: float, space: PhysicsDirectSpaceState3D) -> void:
	for i: int in range(_waves.size() - 1, -1, -1):
		var w: ActiveWave = _waves[i]
		var step := w.speed * delta
		var next_pos := w.pos + w.dir * step
		# Dò tường để sóng gió không bay xuyên qua cột / vách đấu trường.
		_ray_query.from = Vector3(w.pos.x, w.pos.y + 0.55, w.pos.z)
		_ray_query.to = Vector3(next_pos.x, next_pos.y + 0.55, next_pos.z)
		var wall := space.intersect_ray(_ray_query)
		if not wall.is_empty():
			spawn_impact_burst(wall["position"], 5, 3.6, 0.32, Color(0.55, 0.98, 0.96), 0.55, 1.1)
			w.node.queue_free()
			_waves.remove_at(i)
			continue

		w.pos = next_pos
		w.traveled += step
		w.node.global_position = w.pos
		var t := clampf(w.traveled / w.max_dist, 0.0, 1.0)
		var fade := 1.0 - smoothstep(0.75, 1.0, t)
		w.material.set_shader_parameter(&"fade", fade)

		# Truy vấn va chạm hình hộp ngang theo đúng cánh cung gió.
		_box_shape.size = Vector3(w.width * 0.86, w.height, maxf(0.95, step * 1.4))
		_shape_query.shape = _box_shape
		_shape_query.transform = Transform3D(Basis(Vector3.UP, atan2(w.dir.x, w.dir.z)), w.pos)
		for entry: Dictionary in space.intersect_shape(_shape_query, 6):
			var hurtbox := entry.get("collider") as HurtboxComponent
			if hurtbox == null:
				continue
			var hid := hurtbox.get_instance_id()
			if hid in w.hit_ids:
				continue
			w.hit_ids.append(hid)
			_apply_wind_hit(hurtbox, w.damage, w.dir, w.knockback)

		if w.traveled >= w.max_dist:
			w.node.queue_free()
			_waves.remove_at(i)


func _step_rings(delta: float, space: PhysicsDirectSpaceState3D) -> void:
	for i: int in range(_rings.size() - 1, -1, -1):
		var r: ActiveRing = _rings[i]
		r.radius += r.speed * delta
		var t := clampf(r.radius / r.max_radius, 0.0, 1.0)
		var fade := 1.0 - smoothstep(0.72, 1.0, t)
		r.node.scale = Vector3(r.radius, r.height * (1.0 - 0.25 * t), r.radius)
		r.material.set_shader_parameter(&"fade", fade)

		# Bỏ qua truy vấn va chạm cho vòng gió hiệu ứng thuần túy (sóng gầm intro, nổ va tường không sát thương).
		var within_dmg_radius := r.damage_max_radius <= 0.0 or r.radius <= r.damage_max_radius
		if (r.damage > 0 or r.knockback > 0.0) and within_dmg_radius:
			var crest_radius := r.radius * 0.94
			_sphere_shape.radius = crest_radius + r.hit_band_half
			_shape_query.shape = _sphere_shape
			_shape_query.transform = Transform3D(Basis.IDENTITY, Vector3(r.origin.x, r.origin.y + r.height * 0.5, r.origin.z))
			for entry: Dictionary in space.intersect_shape(_shape_query, 8):
				var hurtbox := entry.get("collider") as HurtboxComponent
				if hurtbox == null:
					continue
				var hid := hurtbox.get_instance_id()
				if hid in r.hit_ids:
					continue
				var delta_vec := hurtbox.global_position - r.origin
				var flat_dist := Vector2(delta_vec.x, delta_vec.z).length()
				# Kiểm tra đúng dải vòng mỏng quanh đỉnh sáng (nhỏ hơn visual) để nhảy/lướt xuyên mượt.
				if absf(flat_dist - crest_radius) > r.hit_band_half:
					continue
				if hurtbox.global_position.y > r.origin.y + r.height + 0.25:
					continue
				r.hit_ids.append(hid)
				var push_dir := Vector3(delta_vec.x, 0.0, delta_vec.z)
				push_dir = push_dir.normalized() if push_dir.length_squared() > 0.001 else Vector3.BACK
				_apply_wind_hit(hurtbox, r.damage, push_dir, r.knockback)

		if r.radius >= r.max_radius:
			r.node.queue_free()
			_rings.remove_at(i)


func _step_bursts(delta: float) -> void:
	for i: int in range(_bursts.size() - 1, -1, -1):
		var b: ActiveBurst = _bursts[i]
		b.elapsed += delta
		var t := clampf(b.elapsed / b.duration, 0.0, 1.0)
		var ease_out := 1.0 - pow(1.0 - t, 2.4)
		for p_idx: int in b.puffs.size():
			var puff := b.puffs[p_idx]
			puff.position = b.dirs[p_idx] * (b.speed * b.duration * ease_out)
			var s := b.start_scale * lerpf(0.75, 1.35, ease_out) * (1.0 - smoothstep(0.55, 1.0, t))
			puff.scale = Vector3(s, s * 0.68, s)
		b.mat.albedo_color.a = (1.0 - smoothstep(0.45, 1.0, t)) * 0.85
		if b.elapsed >= b.duration:
			b.root.queue_free()
			_bursts.remove_at(i)


func _apply_wind_hit(hurtbox: HurtboxComponent, damage: int, dir: Vector3, knockback: float) -> bool:
	var info := DamageInfo.new(damage, DamageInfo.Type.WIND, dir * knockback, _owner_boss)
	info.direction = dir
	return hurtbox.receive_hit(info)


func _build_telegraph_mesh() -> void:
	var plane := PlaneMesh.new()
	plane.size = Vector2.ONE
	_telegraph_mat = ShaderMaterial.new()
	_telegraph_mat.shader = TELEGRAPH_SHADER
	_telegraph = MeshInstance3D.new()
	_telegraph.name = &"WindTelegraph"
	_telegraph.mesh = plane
	_telegraph.material_override = _telegraph_mat
	_telegraph.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_telegraph.hide()
	add_child(_telegraph)


func _build_crescent_mesh() -> ArrayMesh:
	# Lưỡi liềm gió 3D sắc lẹm hướng về +Z với đuôi dải gió vuốt cong rõ nét, chuẩn hóa ngang = 1.0
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var segs := 20
	var half_arc := 1.24
	for i: int in segs:
		var u0 := float(i) / float(segs)
		var u1 := float(i + 1) / float(segs)
		var a0 := lerpf(-half_arc, half_arc, u0)
		var a1 := lerpf(-half_arc, half_arc, u1)
		var t0 := sin(u0 * PI)
		var t1 := sin(u1 * PI)
		var front0 := Vector3(sin(a0) * 0.58, 0.12 * t0, cos(a0) * 0.62)
		var front1 := Vector3(sin(a1) * 0.58, 0.12 * t1, cos(a1) * 0.62)
		var back0 := Vector3(sin(a0) * 0.44, -0.05 * t0, cos(a0) * 0.62 - (0.56 * t0 + 0.10))
		var back1 := Vector3(sin(a1) * 0.44, -0.05 * t1, cos(a1) * 0.62 - (0.56 * t1 + 0.10))
		var top0 := front0.lerp(back0, 0.28) + Vector3(0.0, 0.36 * t0 + 0.04, 0.0)
		var top1 := front1.lerp(back1, 0.28) + Vector3(0.0, 0.36 * t1 + 0.04, 0.0)

		_emit_quad(st, back0, back1, top1, top0, Vector2(u0, 0.0), Vector2(u1, 0.0), Vector2(u1, 0.72), Vector2(u0, 0.72))
		_emit_quad(st, top0, top1, front1, front0, Vector2(u0, 0.72), Vector2(u1, 0.72), Vector2(u1, 1.0), Vector2(u0, 1.0))
	st.generate_normals()
	return st.commit()


func _build_ring_mesh() -> ArrayMesh:
	# Vòng sóng bão 3D bán kính chuẩn = 1.0, vách đứng cao rõ ràng kết hợp vành gợn sát mặt đất
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var segs := 36
	for i: int in segs:
		var u0 := float(i) / float(segs)
		var u1 := float(i + 1) / float(segs)
		var a0 := u0 * TAU
		var a1 := u1 * TAU
		var c0 := cos(a0); var s0 := sin(a0)
		var c1 := cos(a1); var s1 := sin(a1)
		var inner0 := Vector3(c0 * 0.68, 0.02, s0 * 0.68)
		var inner1 := Vector3(c1 * 0.68, 0.02, s1 * 0.68)
		var crest0 := Vector3(c0 * 0.96, 0.82, s0 * 0.96)
		var crest1 := Vector3(c1 * 0.96, 0.82, s1 * 0.96)
		var outer0 := Vector3(c0 * 1.06, 0.04, s0 * 1.06)
		var outer1 := Vector3(c1 * 1.06, 0.04, s1 * 1.06)
		_emit_quad(st, inner0, inner1, crest1, crest0, Vector2(u0, 0.0), Vector2(u1, 0.0), Vector2(u1, 0.78), Vector2(u0, 0.78))
		_emit_quad(st, crest0, crest1, outer1, outer0, Vector2(u0, 0.78), Vector2(u1, 0.78), Vector2(u1, 1.0), Vector2(u0, 1.0))
	st.generate_normals()
	return st.commit()


func _emit_quad(st: SurfaceTool, p0: Vector3, p1: Vector3, p2: Vector3, p3: Vector3,
		uv0: Vector2, uv1: Vector2, uv2: Vector2, uv3: Vector2) -> void:
	st.set_uv(uv0); st.add_vertex(p0)
	st.set_uv(uv1); st.add_vertex(p1)
	st.set_uv(uv2); st.add_vertex(p2)
	st.set_uv(uv0); st.add_vertex(p0)
	st.set_uv(uv2); st.add_vertex(p2)
	st.set_uv(uv3); st.add_vertex(p3)


func _build_wind_shard_mesh() -> ArrayMesh:
	# Lưỡi mảnh gió hình thoi mảnh sắc hướng dọc -Z (khớp Basis.looking_at) dùng cho vụ nổ gió va tường.
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var tip := Vector3(0.0, 0.0, -0.82)
	var tail := Vector3(0.0, 0.0, 0.55)
	var left := Vector3(-0.14, 0.0, -0.05)
	var right := Vector3(0.14, 0.0, -0.05)
	var top := Vector3(0.0, 0.14, -0.05)
	var bot := Vector3(0.0, -0.14, -0.05)
	_emit_quad(st, tail, left, tip, right, Vector2(0, 0), Vector2(0, 0.5), Vector2(1, 1), Vector2(1, 0.5))
	_emit_quad(st, tail, bot, tip, top, Vector2(0, 0), Vector2(0, 0.5), Vector2(1, 1), Vector2(1, 0.5))
	st.generate_normals()
	return st.commit()
