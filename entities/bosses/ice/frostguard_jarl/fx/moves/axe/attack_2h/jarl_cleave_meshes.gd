class_name JarlCleaveMeshes
extends RefCounted
## Bộ dựng mesh đa tầng cho đòn 2H_attack của Frostguard Jarl:
## Sóng chém rìu 3 lớp nghiêng chéo, Swing Smear bổ rìu 2 tay từ trên xuống,
## Lưỡi chém trời khổng lồ đa mặt cắt, Mũi cày sóng tuyết chữ V và 2 biến thể mảng băng dựng bờ rãnh.

static var _slab_a: ArrayMesh
static var _slab_b: ArrayMesh


## 2 biến thể vảy/mảng băng dựng sắc cạnh bật dọc hai bờ rãnh xẻ đất (chỉ hình ảnh, không collider).
static func get_crust_slab_meshes() -> Array[ArrayMesh]:
	if _slab_a == null:
		_slab_a = _build_slab_a()
		_slab_b = _build_slab_b()
	return [_slab_a, _slab_b]


## Lưỡi sóng chém chéo dọc 3 tầng dày dặn cho pha bay đầu đòn (UV.y = 1 mũi cắt, UV.y = 0 đuôi gió).
static func build_diagonal_wave_mesh(height: float, depth: float, thickness: float = 0.42) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var hh := height * 0.5
	var hd := depth * 0.5
	# Tầng 1: mặt lưỡi liềm chính đứng theo trục Y.
	_add_uv_quad(st, Vector3(0.0, -hh, -hd), Vector3(0.0, hh, -hd), Vector3(0.0, hh, hd), Vector3(0.0, -hh, hd))
	# Tầng 2 & 3: hai lớp vây lệch phải/trái tạo độ dày 3D bắt mắt từ góc camera top-down 45 độ.
	_add_uv_quad(st, Vector3(-thickness, -hh * 0.88, -hd * 0.85), Vector3(0.0, hh * 0.92, -hd * 0.85),
		Vector3(0.0, hh * 0.92, hd * 0.92), Vector3(-thickness, -hh * 0.88, hd * 0.92))
	_add_uv_quad(st, Vector3(0.0, -hh * 0.92, -hd * 0.85), Vector3(thickness, hh * 0.88, -hd * 0.85),
		Vector3(thickness, hh * 0.88, hd * 0.92), Vector3(0.0, -hh * 0.92, hd * 0.92))
	# Lớp sống ngang vắt ở trung tâm giữ rõ độ bén khi nhìn thẳng từ trên xuống.
	_add_uv_quad(st, Vector3(-thickness * 0.95, 0.0, -hd * 0.82), Vector3(thickness * 0.95, 0.0, -hd * 0.82),
		Vector3(thickness * 0.85, 0.14, hd * 0.96), Vector3(-thickness * 0.85, 0.14, hd * 0.96))
	st.generate_normals()
	return st.commit()


## Dải Swing Smear bổ rìu 2H từ cao bên trái boss vòng chéo rộng xuống sát mặt đất phía trước phải.
## Khớp jarl_ice_slash.gdshader mode 1: UV.x = tiến độ cung vung, UV.y = mép trong -> lưỡi cắt ngoài.
static func build_2h_diagonal_smear_mesh(radius: float = 3.9, arc_rad: float = 2.6, band_width: float = 1.65, segments: int = 28) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var r_in := maxf(radius - band_width, 0.45)
	var r_out := radius
	for i: int in range(segments):
		var u0 := float(i) / float(segments)
		var u1 := float(i + 1) / float(segments)
		# Đi từ trên đỉnh đầu (theta ~ 0.12 rad) quét sâu qua mặt đất phía trước (-PI*0.42 -> +PI*0.32 trên mặt nghiêng).
		var a0 := lerpf(-0.45, arc_rad * 0.65, u0)
		var a1 := lerpf(-0.45, arc_rad * 0.65, u1)
		var p_in0 := _smear_point(a0, u0, r_in)
		var p_out0 := _smear_point(a0, u0, r_out)
		var p_in1 := _smear_point(a1, u1, r_in)
		var p_out1 := _smear_point(a1, u1, r_out)
		_quad_raw_uv(st, p_in0, p_in1, p_out1, p_out0,
			Vector2(u0, 0.0), Vector2(u1, 0.0), Vector2(u1, 1.0), Vector2(u0, 1.0))
	st.generate_normals()
	return st.commit()


static func _smear_point(theta: float, u: float, r: float) -> Vector3:
	# Cung quét từ trên đỉnh (+Y ~ 3.5m, +X bên trái) vòng xa ra trước (+Z) rồi cắm gần sàn bên phải (-X, Y thấp).
	var fwd := sin(theta + 0.45) * r * 1.15
	var up := cos(theta + 0.45) * r * 0.92 + lerpf(1.4, -0.55, u)
	var side := lerpf(1.35, -1.55, u)
	return Vector3(side, maxf(up, -0.85), fwd)


## Lưỡi chém trời khổng lồ đa mặt cắt (nghiêng từ trời xuống đất, dày khối nhìn rõ từ mọi góc camera).
## Khớp jarl_ice_cleave.gdshader mode 2: UV.x = 1.0 mép trước, UV.x = 0.0 đuôi lửa băng; UV.y = 0 sàn -> 1 trời.
static func build_sky_cleave_blade_mesh(blade_depth: float, blade_width: float, sky_height: float, slant_deg: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var slant_z := -tan(deg_to_rad(slant_deg)) * sky_height
	var hw := blade_width * 0.5
	var d_front := blade_depth * 0.55
	var d_back := -blade_depth * 0.95

	# 1. Lưỡi chính đứng giữa trời (trục đứng trung tâm +Z là mũi cắt phía trước).
	_quad_raw_uv(
		st,
		Vector3(0.0, 0.0, d_back),
		Vector3(0.0, 0.0, d_front),
		Vector3(0.0, sky_height, d_front + slant_z),
		Vector3(0.0, sky_height, d_back + slant_z),
		Vector2(0.0, 0.0), Vector2(1.0, 0.0), Vector2(1.0, 1.0), Vector2(0.0, 1.0)
	)
	# 2. Hai cánh chữ V tỏa ra hai bên thân lưỡi chém để tạo độ dày khổng lồ khi nhìn từ camera 45 độ.
	for side: float in [-1.0, 1.0]:
		_quad_raw_uv(
			st,
			Vector3(side * hw * 0.68, 0.0, d_back * 0.88),
			Vector3(0.0, 0.0, d_front * 0.96),
			Vector3(0.0, sky_height * 0.95, d_front * 0.96 + slant_z * 0.95),
			Vector3(side * hw * 0.68, sky_height * 0.95, d_back * 0.88 + slant_z * 0.95),
			Vector2(0.0, 0.0), Vector2(1.0, 0.0), Vector2(1.0, 1.0), Vector2(0.0, 1.0)
		)
	# 3. Nêm chém xòe thấp sát mặt đất (y = 0 -> 4.6m) tạo lõi sáng rực nơi lưỡi cắt tiếp xúc sàn.
	_quad_raw_uv(
		st,
		Vector3(-hw * 0.85, 0.12, d_back * 0.72),
		Vector3(-hw * 0.12, 0.12, d_front * 1.04),
		Vector3(hw * 0.12, 0.12, d_front * 1.04),
		Vector3(hw * 0.85, 0.12, d_back * 0.72),
		Vector2(0.0, 0.0), Vector2(1.0, 0.02), Vector2(1.0, 0.02), Vector2(0.0, 0.0)
	)
	_quad_raw_uv(
		st,
		Vector3(-hw * 0.56, 2.2, d_back * 0.85 + slant_z * 0.12),
		Vector3(0.0, 2.2, d_front + slant_z * 0.12),
		Vector3(0.0, 4.8, d_front + slant_z * 0.24),
		Vector3(-hw * 0.42, 4.8, d_back * 0.85 + slant_z * 0.24),
		Vector2(0.0, 0.10), Vector2(1.0, 0.10), Vector2(1.0, 0.22), Vector2(0.0, 0.22)
	)
	_quad_raw_uv(
		st,
		Vector3(hw * 0.56, 2.2, d_back * 0.85 + slant_z * 0.12),
		Vector3(0.0, 2.2, d_front + slant_z * 0.12),
		Vector3(0.0, 4.8, d_front + slant_z * 0.24),
		Vector3(hw * 0.42, 4.8, d_back * 0.85 + slant_z * 0.24),
		Vector2(0.0, 0.10), Vector2(1.0, 0.10), Vector2(1.0, 0.22), Vector2(0.0, 0.22)
	)
	st.generate_normals()
	return st.commit()


## Mũi cày sóng tuyết chữ V tung bọt trắng/xanh hai bên điểm lưỡi trời xé mặt đất (jarl_ice_slash mode 0).
static func build_ground_plow_mesh(width: float, depth: float = 2.6) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var hw := width * 0.58
	for side: float in [-1.0, 1.0]:
		_quad_raw_uv(
			st,
			Vector3(side * hw, 1.95, -depth * 0.95),
			Vector3(0.0, 0.18, depth * 0.65),
			Vector3(0.0, 0.0, depth * 0.50),
			Vector3(side * hw * 0.86, 0.05, -depth * 0.82),
			Vector2(0.0 if side < 0.0 else 1.0, 0.0),
			Vector2(0.5, 1.0),
			Vector2(0.5, 0.82),
			Vector2(0.0 if side < 0.0 else 1.0, 0.12)
		)
	st.generate_normals()
	return st.commit()


static func _build_slab_a() -> ArrayMesh:
	var b := _SlabBuilder.new()
	b.add_slab(Vector3.ZERO, Vector3(0.32, 1.0, 0.06), 1.0, 0.58, 0.24, 11)
	b.add_slab(Vector3(-0.22, 0.0, 0.18), Vector3(0.45, 0.88, 0.22), 0.62, 0.34, 0.16, 12)
	return b.commit()


static func _build_slab_b() -> ArrayMesh:
	var b := _SlabBuilder.new()
	b.add_slab(Vector3.ZERO, Vector3(0.28, 1.0, -0.08), 0.96, 0.52, 0.22, 21)
	b.add_slab(Vector3(0.18, 0.0, -0.18), Vector3(0.42, 0.84, -0.24), 0.68, 0.36, 0.17, 22)
	return b.commit()


static func _add_uv_quad(st: SurfaceTool, p0: Vector3, p1: Vector3, p2: Vector3, p3: Vector3) -> void:
	_quad_raw_uv(st, p0, p1, p2, p3, Vector2(0.0, 0.0), Vector2(1.0, 0.0), Vector2(1.0, 1.0), Vector2(0.0, 1.0))


static func _quad_raw_uv(st: SurfaceTool, p0: Vector3, p1: Vector3, p2: Vector3, p3: Vector3, uv0: Vector2, uv1: Vector2, uv2: Vector2, uv3: Vector2) -> void:
	st.set_uv(uv0); st.add_vertex(p0)
	st.set_uv(uv1); st.add_vertex(p1)
	st.set_uv(uv2); st.add_vertex(p2)
	st.set_uv(uv0); st.add_vertex(p0)
	st.set_uv(uv2); st.add_vertex(p2)
	st.set_uv(uv3); st.add_vertex(p3)


# ---------- Helper dựng mảng băng vảy bật bờ rãnh (CW outward + mặt vát sắc) ----------

class _SlabBuilder extends RefCounted:
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var uvs := PackedVector2Array()

	func add_slab(base: Vector3, axis_dir: Vector3, height: float, width: float, thick: float, seed_val: int) -> void:
		var rng := RandomNumberGenerator.new()
		rng.seed = seed_val
		var up := axis_dir.normalized()
		var sx := up.cross(Vector3.FORWARD).normalized()
		if sx.is_zero_approx():
			sx = Vector3.RIGHT
		var sz := sx.cross(up).normalized()
		var low_pts: Array[Vector3] = [
			base + sx * (width * 0.50),
			base + sx * (width * 0.18) + sz * (thick * 0.50),
			base - sx * (width * 0.32) + sz * (thick * 0.45),
			base - sx * (width * 0.52),
			base - sx * (width * 0.20) - sz * (thick * 0.48),
			base + sx * (width * 0.22) - sz * (thick * 0.48),
		]
		var mid_h := height * 0.56
		var mid_pts: Array[Vector3] = [
			base + up * mid_h + sx * (width * 0.44),
			base + up * (mid_h * 1.06) + sx * (width * 0.14) + sz * (thick * 0.36),
			base + up * (mid_h * 0.92) - sx * (width * 0.24) + sz * (thick * 0.34),
			base + up * (mid_h * 0.86) - sx * (width * 0.46),
			base + up * (mid_h * 0.94) - sx * (width * 0.16) - sz * (thick * 0.36),
			base + up * (mid_h * 1.05) + sx * (width * 0.16) - sz * (thick * 0.36),
		]
		var tip := base + up * height + sx * (width * rng.randf_range(0.08, 0.18))
		for i: int in range(6):
			var j := (i + 1) % 6
			var bright := (i == 0 or i == 2 or i == 3 or i == 5)
			_emit_tri(low_pts[j], mid_pts[j], mid_pts[i], 0.0, 0.56, 0.56, bright)
			_emit_tri(low_pts[j], mid_pts[i], low_pts[i], 0.0, 0.56, 0.0, bright)
			_emit_tri(mid_pts[j], tip, mid_pts[i], 0.56, 1.0, 0.56, bright)

	func _emit_tri(p0: Vector3, p1: Vector3, p2: Vector3, h0: float, h1: float, h2: float, bright_facet: bool) -> void:
		var n := (p2 - p0).cross(p1 - p0).normalized()
		if n.is_zero_approx():
			n = Vector3.UP
		var c_base := Color(0.015, 0.11, 0.40, 1.0) if not bright_facet else Color(0.03, 0.20, 0.58, 1.0)
		var c_mid := Color(0.08, 0.48, 0.94, 1.0) if not bright_facet else Color(0.20, 0.72, 1.0, 1.0)
		var c_tip := Color(0.88, 0.98, 1.0, 1.0)
		var pts := [p0, p1, p2]
		var hs := [h0, h1, h2]
		for k: int in range(3):
			var v: Vector3 = pts[k]
			var h: float = hs[k]
			var col := c_base.lerp(c_mid, clampf(h * 1.4, 0.0, 1.0))
			if h > 0.55:
				col = col.lerp(c_tip, clampf((h - 0.55) / 0.45, 0.0, 1.0))
			verts.append(v)
			normals.append(n)
			colors.append(col)
			uvs.append(Vector2(clampf(v.x * 0.5 + 0.5, 0.0, 1.0), clampf(h, 0.0, 1.0)))

	func commit() -> ArrayMesh:
		var arrs: Array = []
		arrs.resize(Mesh.ARRAY_MAX)
		arrs[Mesh.ARRAY_VERTEX] = verts
		arrs[Mesh.ARRAY_NORMAL] = normals
		arrs[Mesh.ARRAY_COLOR] = colors
		arrs[Mesh.ARRAY_TEX_UV] = uvs
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrs)
		return mesh
