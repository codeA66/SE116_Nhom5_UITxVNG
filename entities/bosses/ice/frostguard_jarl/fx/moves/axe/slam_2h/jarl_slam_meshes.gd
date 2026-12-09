class_name JarlSlamMeshes
extends RefCounted
## Bộ dựng mesh đa tầng chuẩn sắc cạnh cho đòn 2H_slam của Frostguard Jarl:
## 1) Hero Glacial Impale Spire có đỉnh chính xác tuyệt đối tại (0, 1, 0) + cụm vảy phụ ôm chân cho cú đâm xuyên;
## 2) Vòng vảy băng hố đập rìu xuyên tâm ngay điểm lưỡi rìu cắm sàn;
## 3) Dải rãnh băng cong liền mạch (Dynamic Curved Ribbon) uốn mượt theo đường đuổi;
## 4) Swing Smear bổ dọc từ trên đỉnh đầu cắm thẳng xuống sàn.

static var _hero_impale_spire: ArrayMesh
static var _crater_crust: ArrayMesh


## Ngọn băng đâm xuyên Hero (CW outward, đỉnh chính xác tại local (0, 1, 0)) giúp snap thân cáo chính xác từng mm.
static func get_hero_impale_spire_mesh() -> ArrayMesh:
	if _hero_impale_spire == null:
		var b := _CrystalBuilder.new()
		# Thân mũi băng chính 6 cạnh sắc với chóp khóa cứng tại (0.0, 1.0, 0.0).
		b.add_exact_tip_lance(Vector3.ZERO, Vector3(0.0, 1.0, 0.0), 0.36, 0.24, 0.56, 6, 911)
		# 4 gai băng phụ xòe thấp quanh chân tạo cảm giác băng xuyên mạnh từ dưới đất lên.
		b.add_spur(Vector3(0.24, 0.0, 0.14), Vector3(0.46, 0.88, 0.22), 0.42, 0.18, 0.12, 5, 912)
		b.add_spur(Vector3(-0.22, 0.0, 0.16), Vector3(-0.44, 0.86, 0.28), 0.38, 0.17, 0.11, 5, 913)
		b.add_spur(Vector3(0.14, 0.0, -0.24), Vector3(0.28, 0.85, -0.45), 0.35, 0.16, 0.10, 5, 914)
		b.add_spur(Vector3(-0.18, 0.0, -0.20), Vector3(-0.38, 0.82, -0.42), 0.31, 0.15, 0.10, 4, 915)
		_hero_impale_spire = b.commit()
	return _hero_impale_spire


## Vòng 10 mảng vảy băng nghiêng tỏa xuyên tâm bao quanh hố đập rìu (bán kính gốc 1.0m, scale theo bán kính hố).
static func get_slam_crater_crust_mesh() -> ArrayMesh:
	if _crater_crust == null:
		var b := _CrystalBuilder.new()
		var rng := RandomNumberGenerator.new()
		rng.seed = 2807
		const COUNT: int = 10
		for i: int in range(COUNT):
			var ang := float(i) * TAU / float(COUNT) + rng.randf_range(-0.14, 0.14)
			var dir_xz := Vector3(cos(ang), 0.0, sin(ang))
			var base := dir_xz * rng.randf_range(0.76, 1.02)
			var lean := (dir_xz * rng.randf_range(0.55, 0.85) + Vector3.UP).normalized()
			var h := rng.randf_range(0.55, 1.05)
			var r_low := rng.randf_range(0.20, 0.32)
			b.add_spur(base, lean, h, r_low, r_low * 0.68, 5, 940 + i)
		_crater_crust = b.commit()
	return _crater_crust


## Dựng dải khe nứt băng liền mạch uốn theo chuỗi tọa độ đường đuổi (UV.x = bề ngang, UV.y = tiến độ đường dài).
## Khớp trực tiếp jarl_ice_rift.gdshader (is_warning_strip = 0.0) và tạo tangent hợp lệ cho hiệu ứng Parallax.
static func build_curved_fissure_ribbon(points: PackedVector3Array, half_width: float) -> ArrayMesh:
	var n := points.size()
	if n < 2:
		return ArrayMesh.new()
	var cum_len := PackedFloat32Array()
	cum_len.resize(n)
	cum_len[0] = 0.0
	for i: int in range(1, n):
		cum_len[i] = cum_len[i - 1] + points[i - 1].distance_to(points[i])
	var total_len := maxf(cum_len[n - 1], 0.01)

	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var left_pts: Array[Vector3] = []
	var right_pts: Array[Vector3] = []
	var v_coords: Array[float] = []
	for i: int in range(n):
		var fwd: Vector3
		if i == 0:
			fwd = points[1] - points[0]
		elif i == n - 1:
			fwd = points[n - 1] - points[n - 2]
		else:
			fwd = points[i + 1] - points[i - 1]
		fwd.y = 0.0
		if fwd.length_squared() < 0.0001:
			fwd = Vector3.BACK
		else:
			fwd = fwd.normalized()
		var side := Vector3(fwd.z, 0.0, -fwd.x)
		var p := Vector3(points[i].x, 0.055, points[i].z)
		left_pts.append(p - side * half_width)
		right_pts.append(p + side * half_width)
		v_coords.append(cum_len[i] / total_len)

	for i: int in range(n - 1):
		var v0: float = v_coords[i]
		var v1: float = v_coords[i + 1]
		var l0: Vector3 = left_pts[i]
		var r0: Vector3 = right_pts[i]
		var l1: Vector3 = left_pts[i + 1]
		var r1: Vector3 = right_pts[i + 1]
		st.set_normal(Vector3.UP); st.set_uv(Vector2(0.0, v0)); st.add_vertex(l0)
		st.set_normal(Vector3.UP); st.set_uv(Vector2(1.0, v0)); st.add_vertex(r0)
		st.set_normal(Vector3.UP); st.set_uv(Vector2(1.0, v1)); st.add_vertex(r1)
		st.set_normal(Vector3.UP); st.set_uv(Vector2(0.0, v0)); st.add_vertex(l0)
		st.set_normal(Vector3.UP); st.set_uv(Vector2(1.0, v1)); st.add_vertex(r1)
		st.set_normal(Vector3.UP); st.set_uv(Vector2(0.0, v1)); st.add_vertex(l1)

	st.generate_tangents()
	return st.commit()


## Dải Swing Smear bổ thẳng từ trên đỉnh đầu gấu giáng xuống điểm đập rìu phía trước (jarl_ice_slash mode 1).
static func build_vertical_slam_smear_mesh(reach_z: float = 4.6, arc_height: float = 4.8, band_width: float = 1.85, segments: int = 24) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i: int in range(segments):
		var u0 := float(i) / float(segments)
		var u1 := float(i + 1) / float(segments)
		# Đi từ trên đầu hơi ngả sau (-0.25 rad) bổ vòng rộng về trước chạm sát mặt đất (+PI * 0.48).
		var a0 := lerpf(-0.32, PI * 0.49, u0)
		var a1 := lerpf(-0.32, PI * 0.49, u1)
		var out0 := Vector3(0.0, cos(a0) * arc_height + 0.15, sin(a0) * reach_z + 0.45)
		var out1 := Vector3(0.0, cos(a1) * arc_height + 0.15, sin(a1) * reach_z + 0.45)
		var in0 := Vector3(0.0, cos(a0) * maxf(arc_height - band_width, 0.5) + 0.15, sin(a0) * maxf(reach_z - band_width * 0.9, 0.5) + 0.45)
		var in1 := Vector3(0.0, cos(a1) * maxf(arc_height - band_width, 0.5) + 0.15, sin(a1) * maxf(reach_z - band_width * 0.9, 0.5) + 0.45)
		# Hai dải chéo nhẹ (+/-X) để nhìn thấy rõ độ dày đường bổ từ góc nhìn camera chéo 45 độ.
		for x_off: float in [-0.28, 0.28]:
			var off_v := Vector3(x_off, 0.0, 0.0)
			st.set_uv(Vector2(u0, 0.0)); st.add_vertex(in0 + off_v * 0.4)
			st.set_uv(Vector2(u1, 0.0)); st.add_vertex(in1 + off_v * 0.4)
			st.set_uv(Vector2(u1, 1.0)); st.add_vertex(out1 + off_v)
			st.set_uv(Vector2(u0, 0.0)); st.add_vertex(in0 + off_v * 0.4)
			st.set_uv(Vector2(u1, 1.0)); st.add_vertex(out1 + off_v)
			st.set_uv(Vector2(u0, 1.0)); st.add_vertex(out0 + off_v)
	st.generate_normals()
	return st.commit()


# ---------- Helper dựng tinh thể CW outward sắc cạnh ----------

class _CrystalBuilder extends RefCounted:
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var uvs := PackedVector2Array()

	func add_exact_tip_lance(base: Vector3, tip: Vector3, low_r: float, mid_r: float, mid_frac: float, sides: int, seed_val: int) -> void:
		var rng := RandomNumberGenerator.new()
		rng.seed = seed_val
		var axis := tip - base
		var height := axis.length()
		var up := axis / maxf(height, 0.001)
		var ref := Vector3.RIGHT if absf(up.y) > 0.9 else Vector3.UP
		var sx := up.cross(ref).normalized()
		var sz := sx.cross(up).normalized()
		var mid_h := height * mid_frac

		var low_ring: Array[Vector3] = []
		var mid_ring: Array[Vector3] = []
		for i: int in range(sides):
			var ang := float(i) * TAU / float(sides)
			var j_low := 1.0 + rng.randf_range(-0.15, 0.15)
			var j_mid := 1.0 + rng.randf_range(-0.14, 0.14)
			var radial := sx * cos(ang) + sz * sin(ang)
			low_ring.append(base + radial * (low_r * j_low) - up * 0.04)
			mid_ring.append(base + up * mid_h + radial * (mid_r * j_mid))

		for i: int in range(sides):
			var j := (i + 1) % sides
			var bright := (i % 2 == 0)
			_emit_tri(low_ring[j], mid_ring[j], mid_ring[i], 0.0, mid_frac, mid_frac, bright)
			_emit_tri(low_ring[j], mid_ring[i], low_ring[i], 0.0, mid_frac, 0.0, bright)
			_emit_tri(mid_ring[j], tip, mid_ring[i], mid_frac, 1.0, mid_frac, bright)

	func add_spur(base: Vector3, axis_dir: Vector3, height: float, low_r: float, mid_r: float, sides: int, seed_val: int) -> void:
		var tip := base + axis_dir.normalized() * height
		add_exact_tip_lance(base, tip, low_r, mid_r, 0.50, sides, seed_val)

	func _emit_tri(p0: Vector3, p1: Vector3, p2: Vector3, h0: float, h1: float, h2: float, bright: bool) -> void:
		var n := (p2 - p0).cross(p1 - p0).normalized()
		if n.is_zero_approx():
			n = Vector3.UP
		var c_base := Color(0.025, 0.15, 0.52, 1.0) if not bright else Color(0.05, 0.26, 0.70, 1.0)
		var c_mid := Color(0.11, 0.56, 0.98, 1.0) if not bright else Color(0.26, 0.78, 1.0, 1.0)
		var c_tip := Color(0.92, 0.99, 1.0, 1.0)
		var pts := [p0, p1, p2]
		var hs := [h0, h1, h2]
		for k: int in range(3):
			var v: Vector3 = pts[k]
			var h: float = hs[k]
			var col := c_base.lerp(c_mid, clampf(h * 1.45, 0.0, 1.0))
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
