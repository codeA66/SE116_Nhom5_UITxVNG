class_name AshwingP2SpiritAnimators
extends RefCounted
## Điều khiển chuyển động 4 nhịp (chậm có điểm khựng -> bùng nhanh -> giữ lực va chạm -> thu hồi êm)
## cùng các lớp VFX bùng sáng, nón phản lực Giáo và 6 dải năng lượng tan biến.

const DATA := preload("res://entities/bosses/dragons/ashwing/phase/attacks/ashwing_phase2_data.gd")
const MESHES := preload("res://entities/bosses/dragons/ashwing/phase/attacks/fx/spirit/ashwing_p2_spirit_meshes.gd")
const VFX := preload("res://entities/bosses/dragons/ashwing/phase/attacks/fx/spirit/ashwing_p2_spirit_v2.gdshader")

enum Kind { AXE, SWORD, SPEAR, BOW }
enum Stage { HIDDEN, WARNING, EMERGE, IDLE, WINDUP, STRIKE, HOLD, RECOVER, ASCEND, DIVE_WARN, DIVE, PULL, REASCEND, DASH }
enum Event { NONE, AXE_SLASH, SWORD_SLASH, SPEAR_LAUNCH, SPEAR_WALL, ARROW_RELEASE, SWORD_LAND, SPEAR_DASH }

const SKY_HEIGHT: float = 13.0
const SHOT_SCALE: float = 1.45
const BOW_STRING_Z: float = -0.46


class Weapon:
	var kind: Kind
	var stage: Stage = Stage.HIDDEN
	var age: float = 0.0
	var idle_time: float = 0.0
	var hold_dur: float = 0.17
	var home: Vector3
	var origin: Vector3
	var hold_pos: Vector3
	var hold_basis: Basis
	var start_basis: Basis
	var aim: Vector3 = Vector3.BACK
	var point: Vector3
	var wall_point: Vector3
	var wall_inward: Vector3 = Vector3.FORWARD
	var dash_end: Vector3
	var launch_emitted: bool = false
	var damage_done: bool = false
	var scale_factor: float = 2.0
	var arrow_scale: float = 1.45
	var half_height: float
	var reach: float
	var released: bool = false
	var release_position: Vector3
	var root: Node3D
	var visual: Node3D
	var body: ShaderMaterial
	var charge: MeshInstance3D
	var glint: MeshInstance3D
	var glint_mat: ShaderMaterial
	var mach_cone: MeshInstance3D
	var wake: MeshInstance3D
	@warning_ignore("shadowed_global_identifier")
	var wrap: MeshInstance3D
	var emerge_funnel: MeshInstance3D
	var emerge_mat: ShaderMaterial
	var swing: MeshInstance3D
	var swing_mat: ShaderMaterial
	var warning: MeshInstance3D
	var warning_mat: ShaderMaterial
	var strings: Array[MeshInstance3D] = []
	var nocked: MeshInstance3D
	var dissolve_ribbons: MeshInstance3D
	var dissolve_sparks: MeshInstance3D
	var dissolve_mat: ShaderMaterial
	var sparks_mat: ShaderMaterial


static func build(parent: Node3D, kind: Kind, mesh: Mesh, arrow: Mesh) -> Weapon:
	var w := Weapon.new()
	w.kind = kind
	w.root = Node3D.new()
	w.root.name = &"P2SpiritWeapon_%d" % kind
	parent.add_child(w.root)
	w.visual = Node3D.new()
	w.root.add_child(w.visual)
	var box := mesh.get_aabb()
	w.half_height = box.size.y * 0.5
	w.reach = box.end.y - box.get_center().y
	w.body = material(0)
	var shell := instance(w.visual, "Body", mesh, w.body)
	shell.position = -box.get_center()

	var wraps := MESHES.build_wind_stream_mesh(0.56 if kind == Kind.SPEAR else 0.78, -1.5, 1.75, 1.7, 0.08, 2)
	w.wrap = instance(w.visual, "WindCoils", wraps, material(1, 0.84))
	w.wrap.rotation.x = -PI * 0.5

	var wake_mesh := MESHES.build_wind_stream_mesh(0.42, -6.2, 0.55, 0.45, 0.11, 3)
	w.wake = instance(w.visual, "AirWake", wake_mesh, material(1, 0.85))
	w.wake.rotation.x = -PI * 0.5
	w.wake.position.y = -w.half_height * 0.65

	var quad := QuadMesh.new()
	quad.size = Vector2(2.0, 2.0)

	w.glint_mat = material(10, 1.0)
	w.glint = instance(w.visual, "ApexGlint", quad, w.glint_mat)
	w.glint.scale = Vector3.ONE * 1.15

	w.emerge_mat = material(1, 0.92)
	w.emerge_funnel = instance(parent, "EmergeFunnel%d" % kind, MESHES.build_emerge_funnel_mesh(), w.emerge_mat)
	w.emerge_funnel.rotation.x = -PI * 0.5

	if kind == Kind.AXE or kind == Kind.SWORD:
		w.swing_mat = material(8, 0.94)
		w.swing = instance(parent, "BladeFollowThrough%d" % kind, MESHES.build_swing_ribbon_mesh(kind == Kind.AXE, w.reach), w.swing_mat)
	if kind == Kind.SPEAR:
		var muzzle := TorusMesh.new()
		muzzle.inner_radius = 0.34
		muzzle.outer_radius = 0.44
		muzzle.rings = 24
		muzzle.ring_segments = 6
		w.charge = instance(w.visual, "TipVortex", muzzle, material(0, 0.92))
		w.charge.position.y = w.reach * 0.88
		w.mach_cone = instance(w.visual, "SpearMachCone", MESHES.build_mach_cone_mesh(), material(1, 0.88))
		w.mach_cone.rotation.x = -PI * 0.5
		w.mach_cone.position.y = w.reach * 0.86
	elif kind == Kind.BOW:
		var release_coil := MESHES.build_wind_stream_mesh(0.36, -0.25, 0.95, 0.65, 0.11, 2)
		w.charge = instance(w.visual, "DrawVortex", release_coil, material(1, 0.94))
		w.charge.position.z = 0.60

	w.warning_mat = material(2)
	w.warning = instance(parent, "SpiritWarning%d" % kind, quad, w.warning_mat)
	w.warning.rotation.x = -PI * 0.5
	w.warning.sorting_offset = 0.9

	w.dissolve_mat = material(5)
	w.sparks_mat = material(7)
	w.dissolve_mat.set_shader_parameter(&"seed", float(kind) * 1.15)
	w.dissolve_ribbons = instance(parent, "SpiritDissolve%d" % kind, MESHES.build_dissolve_ribbons_mesh(), w.dissolve_mat)
	w.dissolve_sparks = instance(parent, "SpiritSparks%d" % kind, MESHES.build_dissolve_sparks_mesh(), w.sparks_mat)
	w.dissolve_ribbons.extra_cull_margin = 6.0
	w.dissolve_sparks.extra_cull_margin = 6.0

	if kind == Kind.BOW:
		var string_mesh := CylinderMesh.new()
		string_mesh.top_radius = 0.018
		string_mesh.bottom_radius = 0.018
		string_mesh.height = 1.0
		string_mesh.radial_segments = 5
		string_mesh.rings = 0
		for i: int in 2:
			w.strings.append(instance(w.visual, "BowString%d" % i, string_mesh, material(0)))
			w.strings[i].show()
		w.nocked = instance(w.visual, "NockedArrow", arrow, material(0))
		w.nocked.scale = Vector3.ONE * SHOT_SCALE

	shell.show()
	reset(w)
	return w


static func material(effect: int, opacity: float = 1.0) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = VFX
	mat.set_shader_parameter(&"effect", effect)
	mat.set_shader_parameter(&"opacity", opacity)
	return mat


static func instance(parent: Node3D, label: String, mesh: Mesh, mat: Material) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.name = label
	node.mesh = mesh
	node.material_override = mat
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.hide()
	parent.add_child(node)
	return node


static func reset(w: Weapon) -> void:
	w.stage = Stage.HIDDEN
	w.age = 0.0
	w.launch_emitted = false
	w.damage_done = false
	w.root.hide()
	w.warning.hide()
	w.wake.hide()
	w.wrap.hide()
	w.glint.hide()
	w.emerge_funnel.hide()
	w.body.set_shader_parameter(&"progress", 0.0)
	w.body.set_shader_parameter(&"bow_pull", 0.0)
	w.root.basis = Basis.IDENTITY
	w.dissolve_ribbons.hide()
	w.dissolve_sparks.hide()
	if w.swing != null:
		w.swing.hide()
	if w.charge != null:
		w.charge.hide()
	if w.mach_cone != null:
		w.mach_cone.hide()
	if w.nocked != null:
		w.nocked.hide()
		_draw_bow(w, 0.0, false)


static func show_warning(w: Weapon, point: Vector3, radius: float, dive: bool) -> void:
	w.point = point
	w.warning.global_position = point + Vector3.UP * 0.08
	var hint_radius := radius / 0.81
	w.warning.scale = Vector3(hint_radius, hint_radius, 1.0)
	w.warning_mat.set_shader_parameter(&"seed", 1.0 if dive else 0.0)
	w.warning_mat.set_shader_parameter(&"opacity", 1.0)
	w.warning_mat.set_shader_parameter(&"progress", 0.0)
	w.warning.show()


static func begin(w: Weapon, target: Vector3, dive: bool, data: DATA = null) -> void:
	if data != null:
		w.arrow_scale = data.p2_spirit_arrow_scale
		w.hold_dur = maxf(data.p2_spirit_impact_hold, 0.04)
	w.origin = w.root.global_position
	w.start_basis = w.root.basis
	w.aim = (target - w.origin).slide(Vector3.UP).normalized()
	if w.aim.is_zero_approx():
		w.aim = Vector3.BACK
	w.released = false
	w.launch_emitted = false
	w.damage_done = false
	w.wrap.show()
	w.glint.hide()
	if w.swing != null:
		w.swing.hide()
	if w.mach_cone != null:
		w.mach_cone.hide()
	_start_stage(w, Stage.ASCEND if dive else Stage.WINDUP)


static func idle(w: Weapon, delta: float) -> void:
	w.idle_time += delta
	var bob := 0.14 * sin(w.idle_time * 2.8)
	w.root.global_position = w.home + Vector3.UP * bob
	w.root.basis = _idle_basis(w)
	w.wrap.rotation.y = w.idle_time * 0.66


static func idle_basis(w: Weapon) -> Basis:
	return _idle_basis(w)


static func step(w: Weapon, delta: float, field: AshwingWindField, data: DATA) -> Event:
	w.age += delta
	if w.stage == Stage.HOLD:
		_step_hold(w)
		return Event.NONE
	if w.stage == Stage.RECOVER:
		_recover(w, _recover_duration(w, data))
		return Event.NONE
	if w.kind == Kind.SWORD and w.stage >= Stage.ASCEND:
		return _step_dive(w, delta, field, data)
	if w.kind == Kind.SPEAR:
		return _step_spear(w, delta, field, data)
	if w.kind == Kind.BOW:
		return _step_bow(w, delta, field, data)
	return _step_slash(w, delta, field, data)


static func dissolve(w: Weapon, u: float) -> void:
	if u <= 0.001:
		w.dissolve_ribbons.global_position = w.root.global_position
		w.dissolve_sparks.global_position = w.root.global_position
		w.dissolve_ribbons.scale = Vector3.ONE * clampf(w.scale_factor * 0.72, 0.65, 2.0)
		w.dissolve_ribbons.show()
		w.dissolve_sparks.show()
	w.body.set_shader_parameter(&"progress", u)
	w.dissolve_mat.set_shader_parameter(&"progress", u)
	w.sparks_mat.set_shader_parameter(&"progress", u)
	w.dissolve_ribbons.rotation.y = u * 1.35
	w.dissolve_sparks.rotation.y = -u * 0.88
	w.root.global_position = w.dissolve_sparks.global_position + Vector3.UP * u * 0.55


static func _step_slash(w: Weapon, delta: float, field: AshwingWindField, data: DATA) -> Event:
	var axe := w.kind == Kind.AXE
	if w.stage == Stage.WINDUP:
		@warning_ignore("confusable_local_declaration")
		var u := _progress(w, data.p2_spirit_axe_windup if axe else data.p2_spirit_sword_windup)
		_track_aim(w, u, delta, field, data)
		@warning_ignore("confusable_local_declaration")
		var yaw := _yaw(w.aim)
		# Rìu giơ cao ngả nhẹ ra sau (giữ thẳng ngả sau), Kiếm xoay ngang.
		@warning_ignore("confusable_local_declaration")
		var coil := yaw * Basis(Vector3.RIGHT, -0.58) if axe else _sword_basis(-1.28, w)
		var move_u := _ease_out_cubic(minf(u / 0.82, 1.0))
		var lift := Vector3.UP * 1.15 if axe else Vector3.UP * 0.18
		w.root.global_position = w.origin.lerp(w.home + lift - w.aim * 0.62, move_u)
		w.root.basis = w.start_basis.slerp(coil, move_u)
		w.wrap.rotation.y += 0.14
		_update_apex_glint(w, u, yaw, Vector3.UP * 1.25 if axe else Vector3.UP * 0.9)
		if u >= 1.0:
			w.glint.hide()
			_start_stage(w, Stage.STRIKE)
		return Event.NONE

	var yaw := _yaw(w.aim)
	var coil := yaw * Basis(Vector3.RIGHT, -0.58) if axe else _sword_basis(-1.28, w)
	var follow := yaw * Basis(Vector3.RIGHT, 1.72) if axe else _sword_basis(1.36, w)
	var u := _progress(w, data.p2_spirit_axe_strike if axe else data.p2_spirit_sword_strike)
	var swing_u := 1.0 - pow(1.0 - u, 3.2)
	w.root.basis = coil.slerp(follow, swing_u)
	w.root.global_position = w.home + Vector3.UP * (lerpf(1.15, -0.56, u) if axe else lerpf(0.18, -0.68, u)) + w.aim * lerpf(-0.62, 0.84, u)
	w.swing.global_transform = Transform3D(yaw.scaled(Vector3.ONE * w.scale_factor), w.root.global_position)
	w.swing_mat.set_shader_parameter(&"progress", swing_u)
	w.swing_mat.set_shader_parameter(&"opacity", 0.94)
	w.swing.show()
	var event := Event.NONE
	if u >= 0.58 and not w.released:
		w.released = true
		event = Event.AXE_SLASH if axe else Event.SWORD_SLASH
	if u >= 1.0:
		_start_hold(w, data.p2_spirit_impact_hold)
	return event


static func _step_bow(w: Weapon, delta: float, field: AshwingWindField, data: DATA) -> Event:
	if w.stage == Stage.WINDUP:
		@warning_ignore("confusable_local_declaration")
		var u := _progress(w, data.p2_spirit_bow_draw)
		_track_aim(w, u, delta, field, data)
		var yaw := _yaw(w.aim)
		var pull := _ease_out_cubic(minf(u / 0.82, 1.0))
		w.root.basis = w.start_basis.slerp(yaw * Basis(Vector3.BACK, -0.14), pull)
		w.root.global_position = w.origin.lerp(w.home - w.aim * 0.34, pull)
		_draw_bow(w, pull, true)
		w.charge.show()
		w.charge.scale = Vector3.ONE * lerpf(0.42, 1.32, pull)
		w.charge.rotation.z += 0.16
		_update_apex_glint(w, u, yaw, w.aim * 0.45)
		if u < 1.0:
			return Event.NONE
		w.glint.hide()
		w.release_position = w.nocked.global_position
		w.nocked.hide()
		_start_stage(w, Stage.STRIKE)
		return Event.ARROW_RELEASE

	var u := _progress(w, data.p2_spirit_bow_release)
	_draw_bow(w, (1.0 - u) * cos(u * TAU * 2.0), false)
	w.root.global_position = w.home + w.aim * lerpf(-0.34, -0.68, _ease_out_cubic(u))
	if u >= 1.0:
		_start_hold(w, data.p2_spirit_impact_hold * 0.75)
	return Event.NONE


static func _step_spear(w: Weapon, delta: float, field: AshwingWindField, data: DATA) -> Event:
	if w.stage == Stage.WINDUP:
		var u := _progress(w, data.p2_spirit_spear_windup)
		_track_aim(w, u, delta, field, data)
		var yaw := _yaw(w.aim)
		var wind_u := _ease_out_cubic(minf(u / 0.82, 1.0))
		w.root.basis = w.start_basis.slerp(yaw * Basis(Vector3.RIGHT, PI * 0.5), wind_u)
		var brace := Vector3(w.home.x, field.arena_center.y + 1.18, w.home.z) - w.aim * 0.92
		w.root.global_position = w.origin.lerp(brace, wind_u)
		w.charge.show()
		w.charge.scale = Vector3.ONE * lerpf(0.55, 1.65, wind_u)
		w.charge.rotation.y += 0.28
		_update_apex_glint(w, u, yaw, Vector3.UP * (w.reach * w.scale_factor * 0.65))
		if u >= 1.0:
			w.glint.hide()
			var hit := field.probe_forward_wall(w.root.global_position, w.aim, 48.0, 0.12)
			w.wall_point = hit.pos
			w.wall_inward = hit.inward
			w.dash_end = Vector3(w.wall_point.x, w.root.global_position.y, w.wall_point.z) - w.aim * (w.reach * w.scale_factor * 0.52)
			w.wake.scale.z = 0.30
			w.wake.show()
			if w.mach_cone != null:
				w.mach_cone.show()
				w.mach_cone.scale = Vector3.ONE
			_start_stage(w, Stage.DASH)
			w.launch_emitted = true
			return Event.SPEAR_LAUNCH
		return Event.NONE

	var next := w.root.global_position.move_toward(w.dash_end, data.p2_spirit_spear_speed * delta)
	w.root.global_position = next
	w.wrap.rotation.y += delta * 17.0
	w.wake.rotation.y += delta * 6.5
	w.wake.scale.z = lerpf(0.30, 1.15, minf(w.age * 9.0, 1.0))
	if w.mach_cone != null:
		w.mach_cone.rotation.y += delta * 14.0
	if next.distance_squared_to(w.dash_end) <= 0.0001:
		# Sau khi lao tới tường: đứng chờ tại vị trí mới sát tường thay vì bay ngược về home cũ.
		var stay := field.clamp_to_arena(w.wall_point + w.wall_inward * maxf(data.p2_spirit_spear_wall_margin, 0.8), 0.9)
		w.home = Vector3(stay.x, w.home.y, stay.z)
		if w.mach_cone != null:
			w.mach_cone.hide()
		_start_hold(w, data.p2_spirit_impact_hold)
		return Event.SPEAR_WALL
	return Event.SPEAR_DASH


static func _step_dive(w: Weapon, delta: float, field: AshwingWindField, data: DATA) -> Event:
	var u: float
	match w.stage:
		Stage.ASCEND:
			u = _progress(w, data.p2_spirit_sword_ascend)
			w.root.global_position = w.origin + Vector3.UP * (SKY_HEIGHT * u * u)
			w.wake.rotation.x = PI * 0.5
			w.wake.position.y = 0.0
			w.wake.show()
			if u >= 1.0:
				w.root.hide()
				var player := _resolve_target(field)
				var spot := field.clamp_to_arena(player.global_position, 0.55) if is_instance_valid(player) else field.arena_center
				show_warning(w, spot, data.p2_spirit_sword_plunge_radius, true)
				_start_stage(w, Stage.DIVE_WARN)
		Stage.DIVE_WARN:
			u = _progress(w, data.p2_spirit_sword_warning)
			if u <= clampf(data.p2_spirit_track_lock_ratio, 0.0, 1.0):
				var player := _resolve_target(field)
				if is_instance_valid(player):
					var tgt := field.clamp_to_arena(player.global_position, 0.55)
					w.point = w.point.move_toward(tgt, maxf(data.p2_spirit_track_turn_speed, 1.0) * delta)
					w.warning.global_position = w.point + Vector3.UP * 0.08
			w.warning_mat.set_shader_parameter(&"progress", u)
			if u >= 1.0:
				w.root.basis = Basis(Vector3.BACK, PI)
				w.root.global_position = w.point + Vector3.UP * (SKY_HEIGHT + w.reach * w.scale_factor)
				w.wake.rotation.x = -PI * 0.5
				w.root.show()
				_start_stage(w, Stage.DIVE)
		Stage.DIVE:
			u = _progress(w, data.p2_spirit_sword_dive)
			w.root.global_position = w.point + Vector3.UP * (SKY_HEIGHT * (1.0 - u * u) + w.reach * w.scale_factor * 0.82)
			if u >= 1.0:
				w.warning.hide()
				w.wake.hide()
				_start_stage(w, Stage.PULL)
				return Event.SWORD_LAND
		Stage.PULL:
			u = _progress(w, data.p2_spirit_sword_pull + data.p2_spirit_impact_hold * 0.65)
			# Khựng dư lực lúc mới cắm đất rồi xoay dựng mũi lên trên rút ra.
			if u < 0.25:
				var jolt := sin(u * TAU * 8.0) * 0.03 * (1.0 - u * 4.0)
				w.root.global_position = w.point + Vector3(jolt, w.reach * w.scale_factor * 0.82, jolt)
				w.root.basis = Basis(Vector3.BACK, PI)
			else:
				var p_u := _ease_in_out_cubic((u - 0.25) / 0.75)
				w.root.global_position = w.point + Vector3.UP * (w.reach * w.scale_factor * 0.82 + 1.28 * p_u)
				w.root.basis = Basis(Vector3.BACK, PI * (1.0 - p_u))
			if u >= 1.0:
				w.origin = w.root.global_position
				w.wake.show()
				_start_stage(w, Stage.REASCEND)
		Stage.REASCEND:
			u = _progress(w, data.p2_spirit_sword_reascend)
			w.root.global_position = w.origin + Vector3.UP * (SKY_HEIGHT * u * u)
			if u >= 1.0:
				w.root.hide()
				w.root.global_position = w.home + Vector3.UP * SKY_HEIGHT
				w.root.basis = _idle_basis(w)
				_start_recover(w)
	return Event.NONE


static func _start_hold(w: Weapon, duration: float) -> void:
	w.wake.hide()
	w.glint.hide()
	if w.charge != null:
		w.charge.hide()
	if w.mach_cone != null:
		w.mach_cone.hide()
	w.hold_pos = w.root.global_position
	w.hold_basis = w.root.basis
	w.hold_dur = maxf(duration, 0.04)
	_start_stage(w, Stage.HOLD)


static func _step_hold(w: Weapon) -> void:
	var u := _progress(w, w.hold_dur)
	var vib := sin(u * TAU * 4.5) * 0.045 * (1.0 - u)
	w.root.global_position = w.hold_pos + Vector3(vib, -vib * 0.5, vib)
	w.root.basis = w.hold_basis
	if w.swing != null and w.swing.visible:
		w.swing_mat.set_shader_parameter(&"opacity", 0.94 * (1.0 - u * 0.55))
	if u >= 1.0:
		_start_recover(w)


static func _draw_bow(w: Weapon, pull: float, arrow_visible: bool) -> void:
	var flex := clampf(pull, 0.0, 1.0)
	w.body.set_shader_parameter(&"bow_pull", flex)
	var nock := Vector3(0.0, 0.0, BOW_STRING_Z - pull * 0.78)
	for i: int in 2:
		var end := Vector3(0.0, 1.56 if i == 0 else -1.56, BOW_STRING_Z - 0.28 * flex)
		var line := end - nock
		w.strings[i].transform = Transform3D(Basis(Quaternion(Vector3.UP, line.normalized())).scaled_local(Vector3(1.0, line.length(), 1.0)), (end + nock) * 0.5)
	var local_arrow_scale := w.arrow_scale / maxf(w.scale_factor, 0.25)
	w.nocked.scale = Vector3.ONE * local_arrow_scale
	w.nocked.position = nock + Vector3.BACK * (1.35 * local_arrow_scale)
	w.nocked.visible = arrow_visible


static func _update_apex_glint(w: Weapon, u: float, yaw: Basis, local_offset: Vector3) -> void:
	if u < 0.72:
		w.glint.hide()
		return
	var g_u := clampf((u - 0.72) / 0.28, 0.0, 1.0)
	w.glint.position = local_offset
	w.glint.basis = yaw
	w.glint_mat.set_shader_parameter(&"progress", g_u)
	w.glint.show()


static func _start_stage(w: Weapon, next: Stage) -> void:
	w.stage = next
	w.age = 0.0


static func _start_recover(w: Weapon) -> void:
	w.wake.hide()
	w.glint.hide()
	if w.charge != null:
		w.charge.hide()
	if w.mach_cone != null:
		w.mach_cone.hide()
	w.origin = w.root.global_position
	w.start_basis = w.root.basis
	_start_stage(w, Stage.RECOVER)


static func _recover(w: Weapon, duration: float) -> void:
	var u := _progress(w, duration)
	var ease_u := _ease_in_out_cubic(u)
	if w.swing != null and w.swing.visible:
		w.swing_mat.set_shader_parameter(&"opacity", 0.42 * (1.0 - smoothstep(0.0, 0.36, u)))
		if u >= 0.36:
			w.swing.hide()
	if not w.root.visible and u >= 0.25:
		w.root.show()
	w.root.global_position = w.origin.lerp(w.home, ease_u)
	w.root.basis = w.start_basis.slerp(_idle_basis(w), ease_u)
	if u >= 1.0:
		w.wrap.hide()
		w.idle_time = 0.0
		_start_stage(w, Stage.IDLE)


static func _track_aim(w: Weapon, u: float, delta: float, field: AshwingWindField, data: DATA) -> void:
	if data == null or u > clampf(data.p2_spirit_track_lock_ratio, 0.0, 1.0):
		return
	var player := _resolve_target(field)
	if not is_instance_valid(player):
		return
	var desired := (player.global_position - w.home).slide(Vector3.UP)
	if desired.length_squared() < 0.01:
		return
	var cur_yaw := atan2(w.aim.x, w.aim.z)
	var tgt_yaw := atan2(desired.x, desired.z)
	var next_yaw := rotate_toward(cur_yaw, tgt_yaw, maxf(data.p2_spirit_track_turn_speed, 0.5) * delta)
	w.aim = Vector3(sin(next_yaw), 0.0, cos(next_yaw))


static func _resolve_target(field: AshwingWindField) -> Node3D:
	if is_instance_valid(field) and is_instance_valid(field.boss) and is_instance_valid(field.boss.target):
		return field.boss.target as Node3D
	if is_instance_valid(field) and field.is_inside_tree():
		return field.get_tree().get_first_node_in_group(&"player") as Node3D
	return null


static func _recover_duration(w: Weapon, data: DATA) -> float:
	match w.kind:
		Kind.AXE: return data.p2_spirit_axe_recover
		Kind.SWORD: return data.p2_spirit_sword_recover
		Kind.SPEAR: return data.p2_spirit_spear_return
		Kind.BOW: return data.p2_spirit_bow_recover
	return 0.45


static func _idle_basis(w: Weapon) -> Basis:
	var yaw := _yaw(w.aim)
	if w.kind == Kind.BOW:
		return yaw * Basis(Vector3.UP, -0.58)
	return yaw * Basis(Vector3.BACK, PI) if w.kind == Kind.SWORD else yaw


static func _sword_basis(sweep: float, w: Weapon) -> Basis:
	return Basis(Vector3.UP, sweep) * _yaw(w.aim) * Basis(Vector3.RIGHT, PI * 0.5)


static func _yaw(dir: Vector3) -> Basis:
	return Basis(Vector3.UP, atan2(dir.x, dir.z))


static func _progress(w: Weapon, duration: float) -> float:
	return clampf(w.age / maxf(duration, 0.01), 0.0, 1.0)


static func _ease_out_cubic(u: float) -> float:
	var t := clampf(u, 0.0, 1.0)
	return 1.0 - pow(1.0 - t, 3.0)


static func _ease_in_out_cubic(u: float) -> float:
	var t := clampf(u, 0.0, 1.0)
	return 4.0 * t * t * t if t < 0.5 else 1.0 - pow(-2.0 * t + 2.0, 3.0) * 0.5
