class_name AshwingWindMeshes
extends RefCounted
## Dựng sẵn các lưới 3D procedural V2 cho hiệu ứng gió Phase 1 (phễu lốc, dải xoắn 3D, vòng dải lụa gió tách lớp, mũi sóng nón lưỡi liềm, tia laser & lưỡi gió cong).


static func build_tornado_funnel_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rad_segs := 20
	var h_segs := 12
	for y_i: int in h_segs:
		var v0 := float(y_i) / h_segs
		var v1 := float(y_i + 1) / h_segs
		var r0 := lerpf(0.16, 1.14, pow(v0, 1.30)) + 0.06 * sin(v0 * PI * 2.0)
		var r1 := lerpf(0.16, 1.14, pow(v1, 1.30)) + 0.06 * sin(v1 * PI * 2.0)
		for a_i: int in rad_segs:
			var u0 := float(a_i) / rad_segs
			var u1 := float(a_i + 1) / rad_segs
			var a0 := u0 * TAU
			var a1 := u1 * TAU
			var p00 := Vector3(cos(a0) * r0, v0, sin(a0) * r0)
			var p10 := Vector3(cos(a1) * r0, v0, sin(a1) * r0)
			var p01 := Vector3(cos(a0) * r1, v1, sin(a0) * r1)
			var p11 := Vector3(cos(a1) * r1, v1, sin(a1) * r1)
			_quad_uv(st, p00, p10, p11, p01, Vector2(u0, v0), Vector2(u1, v0), Vector2(u1, v1), Vector2(u0, v1))
	return st.commit()


## Dựng 3 dải gió xoắn ốc nổi khối gờ V tách khe vừa phải để thấy rõ lõi xoáy xanh bên trong lốc.
static func build_tornado_coils_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var steps := 44
	var turns := 2.85
	var strand_count := 3
	for strand: int in strand_count:
		var base_ang := (float(strand) / float(strand_count)) * TAU
		for i: int in steps:
			var t0 := float(i) / steps
			var t1 := float(i + 1) / steps
			var y0 := lerpf(0.05, 0.98, t0)
			var y1 := lerpf(0.05, 0.98, t1)
			var a0 := base_ang + t0 * turns * TAU
			var a1 := base_ang + t1 * turns * TAU
			var r0 := lerpf(0.24, 1.24, pow(y0, 1.18))
			var r1 := lerpf(0.24, 1.24, pow(y1, 1.18))
			var env0 := pow(maxf(sin(t0 * PI), 0.0), 0.55)
			var env1 := pow(maxf(sin(t1 * PI), 0.0), 0.55)
			var w0 := lerpf(0.040, 0.088, env0)
			var w1 := lerpf(0.040, 0.088, env1)

			var b0 := Vector3(cos(a0) * r0, y0 - w0 * 0.72, sin(a0) * r0)
			var m0 := Vector3(cos(a0) * (r0 * 1.14), y0, sin(a0) * (r0 * 1.14))
			var tp0 := Vector3(cos(a0) * (r0 * 1.02), y0 + w0 * 0.72, sin(a0) * (r0 * 1.02))

			var b1 := Vector3(cos(a1) * r1, y1 - w1 * 0.72, sin(a1) * r1)
			var m1 := Vector3(cos(a1) * (r1 * 1.14), y1, sin(a1) * (r1 * 1.14))
			var tp1 := Vector3(cos(a1) * (r1 * 1.02), y1 + w1 * 0.72, sin(a1) * (r1 * 1.02))

			_quad_uv(st, b0, b1, m1, m0, Vector2(t0, 0.05), Vector2(t1, 0.05), Vector2(t1, 0.50), Vector2(t0, 0.50))
			_quad_uv(st, m0, m1, tp1, tp0, Vector2(t0, 0.50), Vector2(t1, 0.50), Vector2(t1, 0.95), Vector2(t0, 0.95))
	return st.commit()


## Vòng dải lụa gió cong uốn lượn vuốt nhọn 2 đầu (thay thế hoàn toàn vòng hoa nhọn xoay cũ).
static func build_wind_ribbon_ring_mesh(ribbon_count: int = 3, arc_rad: float = 2.65, r_inner: float = 0.58, r_outer: float = 1.18, lift_y: float = 0.24) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var segs := 18
	for rib: int in ribbon_count:
		var base_ang := (float(rib) / maxf(float(ribbon_count), 1.0)) * TAU
		for i: int in segs:
			var t0 := float(i) / segs
			var t1 := float(i + 1) / segs
			var a0 := base_ang + t0 * arc_rad
			var a1 := base_ang + t1 * arc_rad
			var r0 := lerpf(r_inner, r_outer, pow(t0, 0.85))
			var r1 := lerpf(r_inner, r_outer, pow(t1, 0.85))
			var env0 := pow(maxf(sin(t0 * PI), 0.0), 0.72)
			var env1 := pow(maxf(sin(t1 * PI), 0.0), 0.72)
			var w0 := 0.24 * env0 * (1.0 - 0.18 * t0)
			var w1 := 0.24 * env1 * (1.0 - 0.18 * t1)
			var y_base0 := 0.02 + lift_y * 0.22 * t0
			var y_base1 := 0.02 + lift_y * 0.22 * t1
			var y_out0 := y_base0 + lift_y * sin(t0 * PI)
			var y_out1 := y_base1 + lift_y * sin(t1 * PI)

			var p_in0 := Vector3(cos(a0) * maxf(r0 - w0 * 0.5, 0.05), y_base0, sin(a0) * maxf(r0 - w0 * 0.5, 0.05))
			var p_out0 := Vector3(cos(a0) * (r0 + w0 * 0.5), y_out0, sin(a0) * (r0 + w0 * 0.5))
			var p_in1 := Vector3(cos(a1) * maxf(r1 - w1 * 0.5, 0.05), y_base1, sin(a1) * maxf(r1 - w1 * 0.5, 0.05))
			var p_out1 := Vector3(cos(a1) * (r1 + w1 * 0.5), y_out1, sin(a1) * (r1 + w1 * 0.5))
			_quad_uv(st, p_in0, p_in1, p_out1, p_out0, Vector2(t0, 0.0), Vector2(t1, 0.0), Vector2(t1, 1.0), Vector2(t0, 1.0))
	return st.commit()


## 3 tầng lưỡi sóng gió cong lưỡi liềm mảnh sắc xếp sát mũi sóng cho đòn Bite (hai đầu vuốt nhọn hướng hậu).
static func build_bite_crescent_blades_mesh(angle_deg: float = 62.0) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var half_rad := deg_to_rad(angle_deg * 0.5)
	var segs := 28
	var bands := [
		[1.03, 0.078, 0.78, 1.00, 0.00],
		[0.88, 0.062, 0.54, 0.92, 0.030],
		[0.74, 0.048, 0.34, 0.84, -0.030],
	]
	for b_idx: int in bands.size():
		var r_front: float = bands[b_idx][0]
		var chord: float = bands[b_idx][1]
		var h_peak: float = bands[b_idx][2]
		var span_scale: float = bands[b_idx][3]
		var ang_offset: float = bands[b_idx][4]
		for s: int in segs:
			var u0 := float(s) / segs
			var u1 := float(s + 1) / segs
			var a0 := lerpf(-half_rad * span_scale, half_rad * span_scale, u0) + ang_offset
			var a1 := lerpf(-half_rad * span_scale, half_rad * span_scale, u1) + ang_offset
			var bend0 := maxf(cos((u0 - 0.5) * PI), 0.0)
			var bend1 := maxf(cos((u1 - 0.5) * PI), 0.0)
			var sweep0 := pow(1.0 - bend0, 1.4)
			var sweep1 := pow(1.0 - bend1, 1.4)

			var r_lead0 := r_front - 0.17 * sweep0
			var r_trail0 := r_lead0 - chord * pow(bend0, 0.68)
			var r_lead1 := r_front - 0.17 * sweep1
			var r_trail1 := r_lead1 - chord * pow(bend1, 0.68)

			var y_trail := 0.05
			var y_lead0 := 0.05 + h_peak * bend0
			var y_lead1 := 0.05 + h_peak * bend1

			var t0 := Vector3(sin(a0) * r_trail0, y_trail, cos(a0) * r_trail0)
			var t1 := Vector3(sin(a1) * r_trail1, y_trail, cos(a1) * r_trail1)
			var l0 := Vector3(sin(a0) * r_lead0, y_lead0, cos(a0) * r_lead0)
			var l1 := Vector3(sin(a1) * r_lead1, y_lead1, cos(a1) * r_lead1)
			_quad_uv(st, t0, t1, l1, l0, Vector2(u0, 0.0), Vector2(u1, 0.0), Vector2(u1, 1.0), Vector2(u0, 1.0))
	return st.commit()


static func build_orb_shell_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var segs := 18
	for band: int in 2:
		var tilt := Basis.from_euler(Vector3(0.75 if band == 0 else -0.82, 0.0, 0.45 if band == 0 else -0.52))
		for s: int in segs:
			var u0 := float(s) / segs
			var u1 := float(s + 1) / segs
			var a0 := u0 * TAU
			var a1 := u1 * TAU
			var r := 1.28
			var h := 0.22
			var p0 := tilt * Vector3(cos(a0) * r, -h, sin(a0) * r)
			var p1 := tilt * Vector3(cos(a1) * r, -h, sin(a1) * r)
			var q0 := tilt * Vector3(cos(a0) * (r * 1.12), h, sin(a0) * (r * 1.12))
			var q1 := tilt * Vector3(cos(a1) * (r * 1.12), h, sin(a1) * (r * 1.12))
			_quad_uv(st, p0, p1, q1, q0, Vector2(u0, 0.0), Vector2(u1, 0.0), Vector2(u1, 1.0), Vector2(u0, 1.0))
	return st.commit()


static func build_beam_helix_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var steps := 48
	var turns := 4.0
	for strand: int in 2:
		var base_ang := float(strand) * PI
		for i: int in steps:
			var t0 := float(i) / steps
			var t1 := float(i + 1) / steps
			var y0 := lerpf(-0.5, 0.5, t0)
			var y1 := lerpf(-0.5, 0.5, t1)
			var a0 := base_ang + t0 * turns * TAU
			var a1 := base_ang + t1 * turns * TAU
			var r := 1.22
			var w := 0.048
			var b0 := Vector3(cos(a0) * r, y0 - w, sin(a0) * r)
			var t_0 := Vector3(cos(a0) * r, y0 + w, sin(a0) * r)
			var b1 := Vector3(cos(a1) * r, y1 - w, sin(a1) * r)
			var t_1 := Vector3(cos(a1) * r, y1 + w, sin(a1) * r)
			_quad_uv(st, b0, b1, t_1, t_0, Vector2(0.0, t0), Vector2(0.0, t1), Vector2(1.0, t1), Vector2(1.0, t0))
	return st.commit()


## Mũi laser gió Attack 3 thanh mảnh sắc nhọn, đầu kim đặt tại y = 0.0 và đuôi vươn lùi về y = -1.0.
static func build_lance_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rings := [
		[-1.00, 0.02],
		[-0.55, 0.48],
		[-0.18, 1.00],
		[-0.10, 0.72],
		[0.00, 0.01],
	]
	var segs := 12
	for k: int in rings.size() - 1:
		var y0: float = rings[k][0]
		var r0: float = rings[k][1]
		var y1: float = rings[k + 1][0]
		var r1: float = rings[k + 1][1]
		var v0 := clampf(1.0 + y0, 0.0, 1.0)
		var v1 := clampf(1.0 + y1, 0.0, 1.0)
		for s: int in segs:
			var u0 := float(s) / segs
			var u1 := float(s + 1) / segs
			var a0 := u0 * TAU
			var a1 := u1 * TAU
			var p00 := Vector3(cos(a0) * r0, y0, sin(a0) * r0)
			var p10 := Vector3(cos(a1) * r0, y0, sin(a1) * r0)
			var p01 := Vector3(cos(a0) * r1, y1, sin(a0) * r1)
			var p11 := Vector3(cos(a1) * r1, y1, sin(a1) * r1)
			_quad_uv(st, p00, p10, p11, p01, Vector2(u0, v0), Vector2(u1, v0), Vector2(u1, v1), Vector2(u0, v1))
	return st.commit()


## Hai dải lụa gió trắng xoắn 3 vòng ôm quanh thân tia laser gió Attack 3 (y = -1.0 -> -0.02).
static func build_lance_helix_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var steps := 40
	var turns := 3.0
	for strand: int in 2:
		var base_ang := float(strand) * PI
		for i: int in steps:
			var t0 := float(i) / steps
			var t1 := float(i + 1) / steps
			var y0 := lerpf(-1.00, -0.02, t0)
			var y1 := lerpf(-1.00, -0.02, t1)
			var a0 := base_ang + t0 * turns * TAU
			var a1 := base_ang + t1 * turns * TAU
			var r0 := 1.32 * pow(maxf(sin(t0 * PI), 0.0), 0.55)
			var r1 := 1.32 * pow(maxf(sin(t1 * PI), 0.0), 0.55)
			var w := 0.045
			var b0 := Vector3(cos(a0) * r0, y0 - w, sin(a0) * r0)
			var tp0 := Vector3(cos(a0) * r0, y0 + w, sin(a0) * r0)
			var b1 := Vector3(cos(a1) * r1, y1 - w, sin(a1) * r1)
			var tp1 := Vector3(cos(a1) * r1, y1 + w, sin(a1) * r1)
			_quad_uv(st, b0, b1, tp1, tp0, Vector2(0.0, t0), Vector2(0.0, t1), Vector2(1.0, t1), Vector2(1.0, t0))
	return st.commit()


static func build_cone_wedge_mesh(angle_deg: float, inner_r: float, outer_r: float, y_inner: float, y_outer: float, segs_ang: int = 24, segs_rad: int = 6) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var half_rad := deg_to_rad(angle_deg * 0.5)
	for r_i: int in segs_rad:
		var v0 := float(r_i) / segs_rad
		var v1 := float(r_i + 1) / segs_rad
		var rad0 := lerpf(inner_r, outer_r, v0)
		var rad1 := lerpf(inner_r, outer_r, v1)
		var y0 := lerpf(y_inner, y_outer, v0)
		var y1 := lerpf(y_inner, y_outer, v1)
		for a_i: int in segs_ang:
			var u0 := float(a_i) / segs_ang
			var u1 := float(a_i + 1) / segs_ang
			var a0 := lerpf(-half_rad, half_rad, u0)
			var a1 := lerpf(-half_rad, half_rad, u1)
			var p00 := Vector3(sin(a0) * rad0, y0, cos(a0) * rad0)
			var p10 := Vector3(sin(a1) * rad0, y0, cos(a1) * rad0)
			var p01 := Vector3(sin(a0) * rad1, y1, cos(a0) * rad1)
			var p11 := Vector3(sin(a1) * rad1, y1, cos(a1) * rad1)
			_quad_uv(st, p00, p10, p11, p01, Vector2(u0, v0), Vector2(u1, v0), Vector2(u1, v1), Vector2(u0, v1))
	return st.commit()


## Lưỡi gió lưỡi liềm mảnh rộng cánh vuốt nhọn lướt sát mặt sân cho Attack 3.
static func build_rebound_blade_mesh(width_scale: float = 1.0, height_scale: float = 1.0) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var segs := 24
	for s: int in segs:
		var u0 := float(s) / segs
		var u1 := float(s + 1) / segs
		var a0 := lerpf(-1.05, 1.05, u0)
		var a1 := lerpf(-1.05, 1.05, u1)
		var bend0 := maxf(cos(a0 * 1.15), 0.0)
		var bend1 := maxf(cos(a1 * 1.15), 0.0)
		var h0 := pow(bend0, 0.80)
		var h1 := pow(bend1, 0.80)
		var x0 := sin(a0) * 1.55 * width_scale
		var x1 := sin(a1) * 1.55 * width_scale
		var i0 := Vector3(x0, 0.06, lerpf(-0.92, 0.16, bend0) * width_scale)
		var i1 := Vector3(x1, 0.06, lerpf(-0.92, 0.16, bend1) * width_scale)
		var o0 := Vector3(x0, (0.06 + 0.68 * h0) * height_scale, lerpf(-0.92, 0.68, bend0) * width_scale)
		var o1 := Vector3(x1, (0.06 + 0.68 * h1) * height_scale, lerpf(-0.92, 0.68, bend1) * width_scale)
		_quad_uv(st, i0, i1, o1, o0, Vector2(u0, 0.0), Vector2(u1, 0.0), Vector2(u1, 1.0), Vector2(u0, 1.0))
	return st.commit()


## Quạt dải gió cuốn trượt liền mạch nối thẳng sau rìa lõm của lưỡi gió Attack 3 (thay thế đuôi giun tách rời).
static func build_blade_slipstream_wake_mesh(width_scale: float = 1.0) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var segs := 24
	for s: int in segs:
		var u0 := float(s) / segs
		var u1 := float(s + 1) / segs
		var a0 := lerpf(-1.05, 1.05, u0)
		var a1 := lerpf(-1.05, 1.05, u1)
		var bend0 := maxf(cos(a0 * 1.15), 0.0)
		var bend1 := maxf(cos(a1 * 1.15), 0.0)

		var x_f0 := sin(a0) * 1.55 * width_scale
		var x_f1 := sin(a1) * 1.55 * width_scale
		var z_f0 := lerpf(-0.92, 0.16, bend0) * width_scale
		var z_f1 := lerpf(-0.92, 0.16, bend1) * width_scale
		var y_f0 := 0.06 + 0.22 * bend0
		var y_f1 := 0.06 + 0.22 * bend1

		var len0 := lerpf(1.4, 3.6, pow(maxf(bend0, 0.0001), 0.65)) * width_scale
		var len1 := lerpf(1.4, 3.6, pow(maxf(bend1, 0.0001), 0.65)) * width_scale
		var x_b0 := x_f0 * 0.86
		var x_b1 := x_f1 * 0.86
		var z_b0 := z_f0 - len0
		var z_b1 := z_f1 - len1

		var f0 := Vector3(x_f0, y_f0, z_f0)
		var f1 := Vector3(x_f1, y_f1, z_f1)
		var b0 := Vector3(x_b0, 0.05, z_b0)
		var b1 := Vector3(x_b1, 0.05, z_b1)
		_quad_uv(st, b0, b1, f1, f0, Vector2(u0, 0.0), Vector2(u1, 0.0), Vector2(u1, 1.0), Vector2(u0, 1.0))
	return st.commit()


static func _tri_uv(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, uva: Vector2, uvb: Vector2, uvc: Vector2) -> void:
	st.set_uv(uva)
	st.add_vertex(a)
	st.set_uv(uvb)
	st.add_vertex(b)
	st.set_uv(uvc)
	st.add_vertex(c)


static func _quad_uv(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, uva: Vector2, uvb: Vector2, uvc: Vector2, uvd: Vector2) -> void:
	_tri_uv(st, a, b, c, uva, uvb, uvc)
	_tri_uv(st, a, c, d, uva, uvc, uvd)
