class_name AshwingP2SpiritMeshes
extends RefCounted
## Tạo mesh 3D điêu khắc sắc nét cho 4 Thần khí Gió (Rìu, Kiếm, Giáo, Cung, Tên),
## vệt Arc Slash 2 lớp kiểu Pyralon, dải năng lượng tan biến chữ S, và hiệu ứng trồi/xung kích.


static func build_wind_axe_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var col_shaft := Color(0.0, 0.15, 0.0, 1.0)
	var col_collar := Color(0.0, 0.55, 0.9, 1.0)
	var col_panel := Color(1.0, 0.25, 0.2, 1.0)
	var col_edge := Color(0.4, 1.0, 0.1, 1.0)

	# Cán dài với chuôi nhọn, vòng gân cổ điển và đầu mũi giáo đỉnh.
	_add_prism_rod_colored(st, Vector3(0.0, -0.72, 0.0), Vector3(0.0, -0.45, 0.0), 0.02, 0.13, 8, col_collar)
	_add_prism_rod_colored(st, Vector3(0.0, -0.45, 0.0), Vector3(0.0, 2.78, 0.0), 0.072, 0.095, 8, col_shaft)
	_add_prism_rod_colored(st, Vector3(0.0, 2.78, 0.0), Vector3(0.0, 3.58, 0.0), 0.135, 0.012, 6, col_edge)
	for y: float in [-0.36, 0.05, 1.82, 2.66]:
		_add_prism_rod_colored(st, Vector3(0.0, y, 0.0), Vector3(0.0, y + 0.11, 0.0), 0.128, 0.116, 8, col_collar)

	# Hai lưỡi rìu lớn hình bán nguyệt khoét ngạnh sắc nét, có mép vát sáng chói ở rìa ngoài.
	for side: float in [-1.0, 1.0]:
		var pts: Array[Vector3] = [
			Vector3(0.10 * side, 2.02, 0.0),
			Vector3(0.55 * side, 1.88, 0.0),
			Vector3(0.86 * side, 1.44, 0.0),
			Vector3(1.22 * side, 1.66, 0.0),
			Vector3(1.36 * side, 2.24, 0.0),
			Vector3(1.26 * side, 2.78, 0.0),
			Vector3(0.98 * side, 3.22, 0.0),
			Vector3(0.68 * side, 2.86, 0.0),
			Vector3(0.10 * side, 2.58, 0.0),
		]
		var hub := Vector3(0.18 * side, 2.28, 0.0)
		_add_double_fan_blade_colored(st, hub, pts, 0.11, col_panel, col_edge, Vector3.BACK)
	st.generate_normals()
	return st.commit()


static func build_wind_sword_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var col_shaft := Color(0.0, 0.18, 0.0, 1.0)
	var col_collar := Color(0.0, 0.60, 0.9, 1.0)
	var col_panel := Color(1.0, 0.22, 0.2, 1.0)
	var col_edge := Color(0.4, 1.0, 0.1, 1.0)

	# Chuôi kim cương + cán kiếm chắc chắn + crossguard cánh gió uốn lượn.
	_add_prism_rod_colored(st, Vector3(0.0, -0.58, 0.0), Vector3(0.0, -0.34, 0.0), 0.015, 0.15, 6, col_collar)
	_add_prism_rod_colored(st, Vector3(0.0, -0.34, 0.0), Vector3(0.0, 0.44, 0.0), 0.075, 0.095, 6, col_shaft)
	_add_prism_rod_colored(st, Vector3(0.0, 0.44, 0.0), Vector3(0.0, 0.56, 0.0), 0.17, 0.14, 6, col_collar)
	for side: float in [-1.0, 1.0]:
		_add_prism_rod_colored(st, Vector3(0.08 * side, 0.48, 0.0), Vector3(0.44 * side, 0.50, 0.0), 0.125, 0.092, 6, col_collar)
		_add_prism_rod_colored(st, Vector3(0.44 * side, 0.50, 0.0), Vector3(0.78 * side, 0.72, 0.0), 0.092, 0.015, 6, col_edge)
		_add_prism_rod_colored(st, Vector3(0.38 * side, 0.49, 0.0), Vector3(0.56 * side, 0.34, 0.0), 0.06, 0.012, 4, col_collar)
	_add_beveled_blade_colored(st, 0.52, 2.95, 3.62, 0.36, 0.19, 0.135, col_panel, col_edge)
	st.generate_normals()
	return st.commit()


static func build_wind_spear_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var col_shaft := Color(0.0, 0.18, 0.0, 1.0)
	var col_collar := Color(0.0, 0.58, 0.9, 1.0)
	var col_panel := Color(1.0, 0.25, 0.2, 1.0)
	var col_edge := Color(0.4, 1.0, 0.1, 1.0)

	_add_prism_rod_colored(st, Vector3(0.0, -0.78, 0.0), Vector3(0.0, -0.46, 0.0), 0.012, 0.10, 6, col_collar)
	_add_prism_rod_colored(st, Vector3(0.0, -0.46, 0.0), Vector3(0.0, 2.38, 0.0), 0.062, 0.082, 8, col_shaft)
	_add_prism_rod_colored(st, Vector3(0.0, 2.32, 0.0), Vector3(0.0, 2.52, 0.0), 0.145, 0.115, 8, col_collar)
	for side: float in [-1.0, 1.0]:
		_add_prism_rod_colored(st, Vector3(0.08 * side, 2.40, 0.0), Vector3(0.44 * side, 2.46, 0.0), 0.085, 0.045, 5, col_collar)
		_add_prism_rod_colored(st, Vector3(0.44 * side, 2.46, 0.0), Vector3(0.58 * side, 2.78, 0.0), 0.045, 0.010, 4, col_edge)
	_add_beveled_blade_colored(st, 2.46, 3.40, 4.32, 0.31, 0.21, 0.115, col_panel, col_edge)
	st.generate_normals()
	return st.commit()


static func build_wind_bow_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var col_shaft := Color(0.0, 0.24, 0.0, 1.0)
	var col_collar := Color(0.0, 0.65, 0.9, 1.0)
	var col_panel := Color(1.0, 0.30, 0.2, 1.0)
	var col_edge := Color(0.4, 1.0, 0.1, 1.0)

	# Thân cung recurve uốn cong sắc nét với đầu xoắn ốc 2 đầu.
	var limb_pts: Array[Vector3] = [
		Vector3(0.0, 1.56, -0.46),
		Vector3(0.0, 1.68, -0.36),
		Vector3(0.0, 1.60, -0.22),
		Vector3(0.0, 1.38, -0.18),
		Vector3(0.0, 1.05, 0.12),
		Vector3(0.0, 0.58, 0.34),
		Vector3(0.0, 0.0, 0.44),
		Vector3(0.0, -0.58, 0.34),
		Vector3(0.0, -1.05, 0.12),
		Vector3(0.0, -1.38, -0.18),
		Vector3(0.0, -1.60, -0.22),
		Vector3(0.0, -1.68, -0.36),
		Vector3(0.0, -1.56, -0.46),
	]
	for i: int in limb_pts.size() - 1:
		var t_mid := absf(float(i) / float(limb_pts.size() - 2) - 0.5) * 2.0
		var r_a := lerpf(0.115, 0.044, t_mid * 0.68)
		var r_b := lerpf(0.115, 0.044, clampf(t_mid + 0.12, 0.0, 1.0) * 0.68)
		var c := col_collar if (i < 2 or i >= limb_pts.size() - 3) else col_shaft
		_add_prism_rod_colored(st, limb_pts[i], limb_pts[i + 1], r_a, r_b, 8, c)
	for side: float in [-1.0, 1.0]:
		var pts: Array[Vector3] = [
			Vector3(0.0, 0.16 * side, 0.44),
			Vector3(0.0, 0.52 * side, 0.68),
			Vector3(0.0, 0.98 * side, 0.34),
			Vector3(0.0, 1.32 * side, -0.08),
			Vector3(0.0, 0.55 * side, 0.32),
		]
		_add_double_fan_blade_colored(st, Vector3(0.0, 0.68 * side, 0.40), pts, 0.072, col_panel, col_edge, Vector3.RIGHT)
	st.generate_normals()
	return st.commit()


static func build_wind_arrow_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var col_shaft := Color(0.0, 0.35, 0.0, 1.0)
	var col_panel := Color(1.0, 0.55, 0.2, 1.0)
	var col_edge := Color(0.5, 1.0, 0.1, 1.0)

	# Mũi tên lớn sắc bén (~2.7m) dễ nhìn rõ giữa trận chiến.
	_add_prism_rod_colored(st, Vector3(0.0, 0.0, -1.32), Vector3(0.0, 0.0, 0.72), 0.062, 0.068, 8, col_shaft)
	_add_prism_rod_colored(st, Vector3(0.0, 0.0, 0.64), Vector3(0.0, 0.0, 1.48), 0.24, 0.010, 6, col_edge)
	for side: float in [-1.0, 1.0]:
		var fin_h: Array[Vector3] = [
			Vector3(0.06 * side, 0.0, -0.78),
			Vector3(0.32 * side, 0.0, -1.24),
			Vector3(0.14 * side, 0.0, -1.32),
			Vector3(0.05 * side, 0.0, -1.08),
		]
		_add_double_fan_blade_colored(st, Vector3(0.10 * side, 0.0, -1.04), fin_h, 0.024, col_panel, col_edge, Vector3.UP)
		var fin_v: Array[Vector3] = [
			Vector3(0.0, 0.06 * side, -0.78),
			Vector3(0.0, 0.32 * side, -1.24),
			Vector3(0.0, 0.14 * side, -1.32),
			Vector3(0.0, 0.05 * side, -1.08),
		]
		_add_double_fan_blade_colored(st, Vector3(0.0, 0.10 * side, -1.04), fin_v, 0.024, col_panel, col_edge, Vector3.RIGHT)
	st.generate_normals()
	return st.commit()


static func build_horizontal_arc_slash_mesh() -> ArrayMesh:
	# 2 tầng mặt ngang xếp chồng (như Pyralon _disc + _arc_crest) với UV [0..1] chuẩn shader lưỡi liềm.
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_add_arc_quad(st, Vector3(-0.5, 0.0, -0.5), Vector3(0.5, 0.0, -0.5), Vector3(0.5, 0.0, 0.5), Vector3(-0.5, 0.0, 0.5))
	_add_arc_quad(st, Vector3(-0.47, 0.24, -0.44), Vector3(0.47, 0.24, -0.44), Vector3(0.47, 0.24, 0.44), Vector3(-0.47, 0.24, 0.44))
	st.generate_normals()
	return st.commit()


static func build_vertical_arc_slash_mesh() -> ArrayMesh:
	# Hai cánh vát chữ V hướng tới mũi +Z (nên nhìn từ camera 3/4 trên cao xuống vẫn dày khối) + dải cắt mặt sàn.
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_add_arc_quad(st, Vector3(-0.18, 0.02, -0.5), Vector3(-0.18, 1.0, -0.5), Vector3(0.0, 1.0, 0.5), Vector3(0.0, 0.02, 0.5))
	_add_arc_quad(st, Vector3(0.18, 0.02, -0.5), Vector3(0.0, 0.02, 0.5), Vector3(0.0, 1.0, 0.5), Vector3(0.18, 1.0, -0.5))
	_add_arc_quad(st, Vector3(-0.34, 0.05, -0.5), Vector3(0.34, 0.05, -0.5), Vector3(0.34, 0.05, 0.5), Vector3(-0.34, 0.05, 0.5))
	st.generate_normals()
	return st.commit()


static func build_wind_stream_mesh(radius: float, rear: float, front: float, turns: float, width: float, strands: int) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	const SEGMENTS: int = 40
	for strand: int in strands:
		var phase := TAU * float(strand) / float(strands)
		for i: int in SEGMENTS:
			var u0 := float(i) / SEGMENTS
			var u1 := float(i + 1) / SEGMENTS
			var a := _stream_point(u0, phase, radius, rear, front, turns)
			var b := _stream_point(u1, phase, radius, rear, front, turns)
			var normal_a := Vector3(a.x, a.y, 0.0).normalized()
			var normal_b := Vector3(b.x, b.y, 0.0).normalized()
			var w0 := width * lerpf(0.35, 1.0, sin(PI * u0))
			var w1 := width * lerpf(0.35, 1.0, sin(PI * u1))
			_quad_uv(st, a - normal_a * w0, b - normal_b * w1, b + normal_b * w1, a + normal_a * w0,
				Vector2(u0, 0.0), Vector2(u1, 0.0), Vector2(u1, 1.0), Vector2(u0, 1.0))
	st.generate_normals()
	return st.commit()


static func build_swing_ribbon_mesh(vertical: bool, reach: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	const SEGMENTS: int = 32
	var start := -0.52 if vertical else -1.28
	var finish := 1.72 if vertical else 1.36
	for layer: int in 2:
		var radius := reach * (1.0 - float(layer) * 0.11)
		var width := reach * (0.16 if layer == 0 else 0.055)
		for i: int in SEGMENTS:
			var u0 := float(i) / SEGMENTS
			var u1 := float(i + 1) / SEGMENTS
			var a := lerpf(start, finish, u0)
			var b := lerpf(start, finish, u1)
			var da := Vector3(0.0, cos(a), sin(a)) if vertical else Vector3(sin(a), 0.0, cos(a))
			var db := Vector3(0.0, cos(b), sin(b)) if vertical else Vector3(sin(b), 0.0, cos(b))
			var offset := (Vector3.RIGHT if vertical else Vector3.UP) * (float(layer) - 0.36) * 0.28
			_quad_uv(st, offset + da * (radius - width), offset + db * (radius - width),
				offset + db * (radius + width), offset + da * (radius + width),
				Vector2(u0, 0.0), Vector2(u1, 0.0), Vector2(u1, 1.0), Vector2(u0, 1.0))
	st.generate_normals()
	return st.commit()


static func build_dissolve_ribbons_mesh() -> ArrayMesh:
	# 6 dải năng lượng uốn chữ S vuốt nhọn 2 đầu quanh thần khí (theo Concept Art ô 4).
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	const RIBBONS: int = 6
	const SEGS: int = 24
	for r_i: int in RIBBONS:
		var ang := TAU * float(r_i) / float(RIBBONS)
		var rad := lerpf(0.55, 1.05, float(r_i % 2))
		var h_base := -1.1 + float(r_i % 3) * 0.35
		var col := Color(float(r_i) / float(RIBBONS - 1), 0.5 + 0.45 * cos(ang), 0.5 + 0.45 * sin(ang), 1.0)
		st.set_color(col)
		for s: int in SEGS:
			var u0 := float(s) / SEGS
			var u1 := float(s + 1) / SEGS
			var th0 := ang + u0 * 2.8 + sin(u0 * PI * 2.0) * 0.45
			var th1 := ang + u1 * 2.8 + sin(u1 * PI * 2.0) * 0.45
			var r0 := rad * (0.78 + 0.32 * sin(u0 * PI + float(r_i)))
			var r1 := rad * (0.78 + 0.32 * sin(u1 * PI + float(r_i)))
			var p0 := Vector3(cos(th0) * r0, h_base + u0 * 2.85, sin(th0) * r0)
			var p1 := Vector3(cos(th1) * r1, h_base + u1 * 2.85, sin(th1) * r1)
			var n0 := Vector3(cos(th0), 0.0, sin(th0))
			var n1 := Vector3(cos(th1), 0.0, sin(th1))
			var w0 := 0.14 * pow(maxf(sin(PI * u0), 0.0), 0.7)
			var w1 := 0.14 * pow(maxf(sin(PI * u1), 0.0), 0.7)
			_quad_uv(st, p0 - n0 * w0, p1 - n1 * w1, p1 + n1 * w1, p0 + n0 * w0,
				Vector2(u0, 0.0), Vector2(u1, 0.0), Vector2(u1, 1.0), Vector2(u0, 1.0))
	st.generate_normals()
	return st.commit()


static func build_dissolve_sparks_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i: int in 36:
		var phase := float(i) * 2.39996
		var radius := 0.32 + 1.08 * float(i % 6) / 5.0
		var p := Vector3(cos(phase) * radius, -1.05 + float(i) * 0.082, sin(phase) * radius)
		var side := Vector3(cos(phase + 0.9), 0.0, sin(phase + 0.9)) * (0.055 + 0.025 * float(i % 3))
		var up := Vector3.UP * (0.09 + 0.045 * float(i % 4))
		st.set_color(Color(float(i) / 35.0, 0.5 + cos(phase) * 0.45, 0.5 + sin(phase) * 0.45))
		_quad_uv(st, p - side - up, p + side - up, p + side + up, p - side + up,
			Vector2(0.0, 0.0), Vector2(1.0, 0.0), Vector2(1.0, 1.0), Vector2(0.0, 1.0))
	st.generate_normals()
	return st.commit()


static func build_emerge_funnel_mesh() -> ArrayMesh:
	# Cột lốc gió dựng đứng bung lên trời khi thần khí trồi từ lỗ sương.
	return build_wind_stream_mesh(0.95, 0.05, 4.6, 1.35, 0.16, 4)


static func build_mach_cone_mesh() -> ArrayMesh:
	# Nón gió khí động bọc quanh mũi Giáo lúc lao tốc độ cao.
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	const SIDES: int = 18
	for s: int in SIDES:
		var u0 := float(s) / SIDES
		var u1 := float(s + 1) / SIDES
		var a0 := u0 * TAU
		var a1 := u1 * TAU
		var rear0 := Vector3(cos(a0) * 1.15, sin(a0) * 1.15, -2.65)
		var rear1 := Vector3(cos(a1) * 1.15, sin(a1) * 1.15, -2.65)
		var mid0 := Vector3(cos(a0) * 0.52, sin(a0) * 0.52, -0.85)
		var mid1 := Vector3(cos(a1) * 0.52, sin(a1) * 0.52, -0.85)
		var tip := Vector3(0.0, 0.0, 0.55)
		_quad_uv(st, rear0, rear1, mid1, mid0, Vector2(0.0, u0), Vector2(0.0, u1), Vector2(0.6, u1), Vector2(0.6, u0))
		_tri_uv(st, mid0, mid1, tip, Vector2(0.6, u0), Vector2(0.6, u1), Vector2(1.0, 0.5))
	st.generate_normals()
	return st.commit()


static func build_rasenshuriken_blades_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var segs := 14
	for b_idx: int in 4:
		var base_ang := float(b_idx) * (TAU / 4.0)
		for s: int in segs:
			var t0 := float(s) / segs
			var t1 := float(s + 1) / segs
			var r0 := lerpf(0.32, 1.15, t0)
			var r1 := lerpf(0.32, 1.15, t1)
			var a0 := base_ang + t0 * 1.15
			var a1 := base_ang + t1 * 1.15
			var env0 := pow(maxf(sin(t0 * PI), 0.0), 0.65)
			var env1 := pow(maxf(sin(t1 * PI), 0.0), 0.65)
			var w0 := lerpf(0.05, 0.24, env0)
			var w1 := lerpf(0.05, 0.24, env1)
			var d0 := Vector3(cos(a0), 0.0, sin(a0))
			var d1 := Vector3(cos(a1), 0.0, sin(a1))
			var n0 := Vector3(-d0.z, 0.0, d0.x)
			var n1 := Vector3(-d1.z, 0.0, d1.x)
			var y0 := 0.08 + 0.12 * sin(t0 * PI)
			var y1 := 0.08 + 0.12 * sin(t1 * PI)
			_quad_uv(st, d0 * r0 - n0 * w0 + Vector3.UP * y0, d1 * r1 - n1 * w1 + Vector3.UP * y1,
				d1 * r1 + n1 * w1 + Vector3.UP * y1, d0 * r0 + n0 * w0 + Vector3.UP * y0,
				Vector2(t0, 0.0), Vector2(t1, 0.0), Vector2(t1, 1.0), Vector2(t0, 1.0))
	st.generate_normals()
	return st.commit()


static func _stream_point(u: float, phase: float, radius: float, rear: float, front: float, turns: float) -> Vector3:
	var angle := phase + u * TAU * turns
	var r := radius * lerpf(1.36, 0.60, u) * (0.88 + 0.12 * sin(u * PI * 3.0 + phase))
	return Vector3(cos(angle) * r, sin(angle) * r, lerpf(rear, front, u))


static func _add_prism_rod_colored(st: SurfaceTool, a: Vector3, b: Vector3, ra: float, rb: float, sides: int, col: Color) -> void:
	var diff := b - a
	var length := diff.length()
	if length < 0.0001:
		return
	var y_ax := diff / length
	var ref := Vector3.FORWARD if absf(y_ax.dot(Vector3.FORWARD)) < 0.9 else Vector3.RIGHT
	var x_ax := y_ax.cross(ref).normalized()
	var z_ax := x_ax.cross(y_ax).normalized()
	for s: int in sides:
		var u0 := float(s) / sides
		var u1 := float(s + 1) / sides
		var ang0 := u0 * TAU
		var ang1 := u1 * TAU
		var dir0 := x_ax * cos(ang0) + z_ax * sin(ang0)
		var dir1 := x_ax * cos(ang1) + z_ax * sin(ang1)
		_quad_col_uv(st, a + dir0 * ra, a + dir1 * ra, b + dir1 * rb, b + dir0 * rb,
			Vector2(u0, 0.0), Vector2(u1, 0.0), Vector2(u1, 1.0), Vector2(u0, 1.0), col, col, col, col)


static func _add_beveled_blade_colored(st: SurfaceTool, y_base: float, y_shoulder: float, y_tip: float, w_base: float, w_shoulder: float, thick: float, col_panel: Color, col_edge: Color) -> void:
	var tip := Vector3(0.0, y_tip, 0.0)
	var b_l := Vector3(-w_base, y_base, 0.0)
	var b_r := Vector3(w_base, y_base, 0.0)
	var s_l := Vector3(-w_shoulder, y_shoulder, 0.0)
	var s_r := Vector3(w_shoulder, y_shoulder, 0.0)
	var spine_b := Vector3(0.0, y_base, thick)
	var spine_s := Vector3(0.0, y_shoulder, thick * 0.78)
	var spine_b_back := Vector3(0.0, y_base, -thick)
	var spine_s_back := Vector3(0.0, y_shoulder, -thick * 0.78)

	_quad_col_uv(st, b_l, spine_b, spine_s, s_l, Vector2(0.0, 0.0), Vector2(0.5, 0.0), Vector2(0.5, 0.8), Vector2(0.0, 0.8), col_edge, col_panel, col_panel, col_edge)
	_quad_col_uv(st, spine_b, b_r, s_r, spine_s, Vector2(0.5, 0.0), Vector2(1.0, 0.0), Vector2(1.0, 0.8), Vector2(0.5, 0.8), col_panel, col_edge, col_edge, col_panel)
	_tri_col_uv(st, s_l, spine_s, tip, Vector2(0.0, 0.8), Vector2(0.5, 0.8), Vector2(0.5, 1.0), col_edge, col_panel, col_edge)
	_tri_col_uv(st, spine_s, s_r, tip, Vector2(0.5, 0.8), Vector2(1.0, 0.8), Vector2(0.5, 1.0), col_panel, col_edge, col_edge)

	_quad_col_uv(st, spine_b_back, b_l, s_l, spine_s_back, Vector2(0.5, 0.0), Vector2(0.0, 0.0), Vector2(0.0, 0.8), Vector2(0.5, 0.8), col_panel, col_edge, col_edge, col_panel)
	_quad_col_uv(st, b_r, spine_b_back, spine_s_back, s_r, Vector2(1.0, 0.0), Vector2(0.5, 0.0), Vector2(0.5, 0.8), Vector2(1.0, 0.8), col_edge, col_panel, col_panel, col_edge)
	_tri_col_uv(st, spine_s_back, s_l, tip, Vector2(0.5, 0.8), Vector2(0.0, 0.8), Vector2(0.5, 1.0), col_panel, col_edge, col_edge)
	_tri_col_uv(st, s_r, spine_s_back, tip, Vector2(1.0, 0.8), Vector2(0.5, 0.8), Vector2(0.5, 1.0), col_edge, col_panel, col_edge)


static func _add_double_fan_blade_colored(st: SurfaceTool, hub: Vector3, pts: Array, thick: float, col_panel: Color, col_edge: Color, axis: Vector3 = Vector3.BACK) -> void:
	var h_f := hub + axis * thick
	var h_b := hub - axis * thick
	for i: int in pts.size():
		var a: Vector3 = pts[i]
		var b: Vector3 = pts[(i + 1) % pts.size()]
		var v0 := float(i) / float(pts.size())
		var v1 := float(i + 1) / float(pts.size())
		_tri_col_uv(st, h_f, a, b, Vector2(0.5, 0.5), Vector2(1.0, v0), Vector2(1.0, v1), col_panel, col_edge, col_edge)
		_tri_col_uv(st, h_b, b, a, Vector2(0.5, 0.5), Vector2(1.0, v1), Vector2(1.0, v0), col_panel, col_edge, col_edge)


static func _add_arc_quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
	_quad_uv(st, a, b, c, d, Vector2(0.0, 0.0), Vector2(1.0, 0.0), Vector2(1.0, 1.0), Vector2(0.0, 1.0))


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


static func _tri_col_uv(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, uva: Vector2, uvb: Vector2, uvc: Vector2, ca: Color, cb: Color, cc: Color) -> void:
	st.set_color(ca)
	st.set_uv(uva)
	st.add_vertex(a)
	st.set_color(cb)
	st.set_uv(uvb)
	st.add_vertex(b)
	st.set_color(cc)
	st.set_uv(uvc)
	st.add_vertex(c)


static func _quad_col_uv(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, uva: Vector2, uvb: Vector2, uvc: Vector2, uvd: Vector2, ca: Color, cb: Color, cc: Color, cd: Color) -> void:
	_tri_col_uv(st, a, b, c, uva, uvb, uvc, ca, cb, cc)
	_tri_col_uv(st, a, c, d, uva, uvc, uvd, ca, cc, cd)
