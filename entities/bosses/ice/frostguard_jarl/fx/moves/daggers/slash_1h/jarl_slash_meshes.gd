class_name JarlSlashMeshes
extends RefCounted
## Bộ dựng mesh đa tầng chuẩn sắc nét cho đòn 1H_slash của Frostguard Jarl:
## 3 biến thể cụm tinh thể bất đối xứng (chân có mảnh băng vỡ bám nền), mép băng viền khe,
## lưỡi liềm 2 tầng ngang, dải swing smear quanh tay, dải khí lạnh chữ S và chùm sao lấp lánh.

static var _cluster_a: ArrayMesh
static var _cluster_b: ArrayMesh
static var _cluster_c: ArrayMesh
static var _rim_shard: ArrayMesh
static var _shatter_ribbons: ArrayMesh
static var _glint_cluster: ArrayMesh


static func get_cluster_meshes() -> Array[ArrayMesh]:
	if _cluster_a == null:
		_cluster_a = _build_cluster_a()
		_cluster_b = _build_cluster_b()
		_cluster_c = _build_cluster_c()
	return [_cluster_a, _cluster_b, _cluster_c]


static func get_rim_shard_mesh() -> ArrayMesh:
	if _rim_shard == null:
		var b := _FacetBuilder.new()
		b.add_spire(Vector3.ZERO, Vector3(0.24, 1.0, 0.10), 1.0, 0.34, 0.24, 5, 0.18, 17)
		b.add_spire(Vector3(-0.18, 0.0, 0.08), Vector3(-0.32, 0.92, 0.24), 0.56, 0.22, 0.16, 4, 0.16, 23)
		_rim_shard = b.commit()
	return _rim_shard


static func get_shatter_ribbons_mesh() -> ArrayMesh:
	if _shatter_ribbons == null:
		_shatter_ribbons = _build_shatter_ribbons()
	return _shatter_ribbons


static func get_glint_cluster_mesh() -> ArrayMesh:
	if _glint_cluster == null:
		_glint_cluster = _build_glint_cluster()
	return _glint_cluster


## Lưỡi liềm ngang 2 tầng (tầng chính + mào sóng trên) chuẩn UV [0..1] cho jarl_ice_slash.gdshader mode 0.
## UV.y = 1 ứng với mũi bay phía trước (+Z), UV.y = 0 ứng với đuôi gió lạnh (-Z).
static func build_horizontal_crescent_mesh(width: float, depth: float, crest_height: float = 0.34) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var hw := width * 0.5
	var hd := depth * 0.5
	# Tầng 1: mặt lưỡi liềm chính rộng ôm sát chiều ngang đường chém.
	_add_uv_quad(
		st,
		Vector3(-hw, 0.0, -hd),
		Vector3(hw, 0.0, -hd),
		Vector3(hw, 0.0, hd),
		Vector3(-hw, 0.0, hd)
	)
	# Tầng 2: mào băng nâng nhẹ phía trên + nghiêng mũi tạo độ dày 3D rõ từ góc nhìn camera 45 độ.
	_add_uv_quad(
		st,
		Vector3(-hw * 0.92, crest_height * 0.65, -hd * 0.88),
		Vector3(hw * 0.92, crest_height * 0.65, -hd * 0.88),
		Vector3(hw * 0.88, crest_height, hd * 0.92),
		Vector3(-hw * 0.88, crest_height, hd * 0.92)
	)
	# Tầng 3: sống cắt đứng vát nhẹ chính giữa để nhìn từ bên hông cũng thấy khối băng xé gió.
	_add_uv_quad(
		st,
		Vector3(-hw * 0.72, -crest_height * 0.45, -hd * 0.78),
		Vector3(hw * 0.72, -crest_height * 0.45, -hd * 0.78),
		Vector3(hw * 0.78, crest_height * 0.18, hd * 0.96),
		Vector3(-hw * 0.78, crest_height * 0.18, hd * 0.96)
	)
	st.generate_normals()
	return st.commit()


## Dải vệt chém swing smear cong ôm theo vòng vung tay phải -> trái (UV.x = tiến độ cung, UV.y = mép trong -> mép ngoài).
static func build_swing_smear_mesh(radius: float, arc_rad: float, band_width: float = 1.25, segments: int = 28) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var start_ang := -arc_rad * 0.52
	var end_ang := arc_rad * 0.58
	var r_in := maxf(radius - band_width, 0.35)
	var r_out := radius
	for i: int in range(segments):
		var u0 := float(i) / float(segments)
		var u1 := float(i + 1) / float(segments)
		var a0 := lerpf(start_ang, end_ang, u0)
		var a1 := lerpf(start_ang, end_ang, u1)
		# Nhát chém hơi chúc xuống nhẹ từ vai phải sang hông trái cho khớp đòn 1H_slash.
		var y0 := lerpf(0.32, -0.22, u0)
		var y1 := lerpf(0.32, -0.22, u1)
		var in0 := Vector3(sin(a0) * r_in, y0, cos(a0) * r_in)
		var out0 := Vector3(sin(a0) * r_out, y0 + 0.08, cos(a0) * r_out)
		var in1 := Vector3(sin(a1) * r_in, y1, cos(a1) * r_in)
		var out1 := Vector3(sin(a1) * r_out, y1 + 0.08, cos(a1) * r_out)
		_quad_raw_uv(st, in0, in1, out1, out0, Vector2(u0, 0.0), Vector2(u1, 0.0), Vector2(u1, 1.0), Vector2(u0, 1.0))
	st.generate_normals()
	return st.commit()


# ---------- 3 biến thể cụm tinh thể bất đối xứng (mỗi tam giác tách đỉnh để mặt vát sắc cạnh) ----------

static func _build_cluster_a() -> ArrayMesh:
	# Biến thể A: Trụ gai chính cao nghiêng sắc + 2 gai phụ chĩa xiên + 3 mẩu băng vỡ ôm chân tiếp xúc sàn.
	var b := _FacetBuilder.new()
	b.add_spire(Vector3.ZERO, Vector3(0.08, 1.0, -0.06), 1.00, 0.44, 0.31, 6, 0.16, 101)
	b.add_spire(Vector3(0.24, 0.0, 0.14), Vector3(0.42, 0.90, 0.24), 0.60, 0.26, 0.18, 5, 0.18, 102)
	b.add_spire(Vector3(-0.22, 0.0, -0.10), Vector3(-0.38, 0.92, -0.18), 0.46, 0.23, 0.15, 5, 0.16, 103)
	b.add_spire(Vector3(0.06, 0.0, -0.26), Vector3(0.18, 0.72, -0.68), 0.28, 0.22, 0.14, 4, 0.14, 104)
	b.add_spire(Vector3(-0.20, 0.0, 0.22), Vector3(-0.55, 0.68, 0.48), 0.24, 0.20, 0.13, 4, 0.14, 105)
	return b.commit()


static func _build_cluster_b() -> ArrayMesh:
	# Biến thể B: Vây băng hà dẹt sắc như lưỡi rìu trồi lên + 2 răng băng chéo + chân băng vỡ.
	var b := _FacetBuilder.new()
	b.add_blade_fin(Vector3.ZERO, Vector3(0.14, 1.0, 0.04), 0.96, 0.56, 0.24, 201)
	b.add_spire(Vector3(-0.26, 0.0, 0.12), Vector3(-0.46, 0.88, 0.20), 0.54, 0.24, 0.16, 5, 0.18, 202)
	b.add_spire(Vector3(0.26, 0.0, -0.14), Vector3(0.50, 0.84, -0.24), 0.42, 0.21, 0.14, 5, 0.16, 203)
	b.add_spire(Vector3(0.02, 0.0, 0.24), Vector3(0.10, 0.66, 0.74), 0.25, 0.22, 0.13, 4, 0.15, 204)
	return b.commit()


static func _build_cluster_c() -> ArrayMesh:
	# Biến thể C: Cặp gai đôi chẻ chữ V bất đối xứng + cụm răng băng rìa chân.
	var b := _FacetBuilder.new()
	b.add_spire(Vector3(-0.12, 0.0, 0.02), Vector3(-0.22, 0.97, 0.08), 0.94, 0.36, 0.25, 6, 0.17, 301)
	b.add_spire(Vector3(0.16, 0.0, -0.05), Vector3(0.32, 0.94, -0.12), 0.76, 0.31, 0.21, 5, 0.17, 302)
	b.add_spire(Vector3(0.04, 0.0, 0.22), Vector3(0.08, 0.76, 0.64), 0.36, 0.22, 0.14, 5, 0.15, 303)
	b.add_spire(Vector3(-0.24, 0.0, -0.18), Vector3(-0.56, 0.66, -0.50), 0.26, 0.20, 0.12, 4, 0.15, 304)
	return b.commit()


static func _build_shatter_ribbons() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	const STRIPS: int = 5
	const SEGS: int = 12
	for s: int in range(STRIPS):
		var seed_r := float(s) / float(STRIPS)
		var ang0 := seed_r * TAU
		var radius := 0.28 + 0.18 * fmod(float(s) * 0.618, 1.0)
		var col := Color(seed_r, 0.4 + 0.6 * fmod(float(s) * 0.37, 1.0), 0.5, 1.0)
		for i: int in range(SEGS):
			var u0 := float(i) / float(SEGS)
			var u1 := float(i + 1) / float(SEGS)
			var a0 := ang0 + u0 * 2.2
			var a1 := ang0 + u1 * 2.2
			var y0 := u0 * 1.45
			var y1 := u1 * 1.45
			var w0 := 0.12 * sin(u0 * PI) + 0.02
			var w1 := 0.12 * sin(u1 * PI) + 0.02
			var c0 := Vector3(cos(a0) * radius, y0, sin(a0) * radius)
			var c1 := Vector3(cos(a1) * radius, y1, sin(a1) * radius)
			var side0 := Vector3(-sin(a0), 0.25, cos(a0)).normalized() * w0
			var side1 := Vector3(-sin(a1), 0.25, cos(a1)).normalized() * w1
			_quad_colored_uv(st, c0 - side0, c1 - side1, c1 + side1, c0 + side0,
				Vector2(u0, 0.0), Vector2(u1, 0.0), Vector2(u1, 1.0), Vector2(u0, 1.0), col)
	st.generate_normals()
	return st.commit()


static func _build_glint_cluster() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rng := RandomNumberGenerator.new()
	rng.seed = 4077
	for i: int in range(12):
		var ang := rng.randf_range(0.0, TAU)
		var dist := rng.randf_range(0.18, 0.95)
		var center := Vector3(cos(ang) * dist, rng.randf_range(0.08, 0.85), sin(ang) * dist)
		var sz := rng.randf_range(0.14, 0.30)
		# alpha = 0.5 đánh dấu chế độ cluster bay tản trong jarl_ice_impact.gdshader effect == 3.
		var col := Color(rng.randf(), rng.randf(), rng.randf(), 0.5)
		# 2 quad chéo nhau để nhìn sắc nét từ mọi hướng camera mà không cần billboard riêng từng node.
		var rx := Vector3(sz, 0.0, 0.0)
		var rz := Vector3(0.0, 0.0, sz)
		var ry := Vector3(0.0, sz, 0.0)
		_quad_colored_uv(st, center - rx - ry, center + rx - ry, center + rx + ry, center - rx + ry,
			Vector2(0.0, 0.0), Vector2(1.0, 0.0), Vector2(1.0, 1.0), Vector2(0.0, 1.0), col)
		_quad_colored_uv(st, center - rz - ry, center + rz - ry, center + rz + ry, center - rz + ry,
			Vector2(0.0, 0.0), Vector2(1.0, 0.0), Vector2(1.0, 1.0), Vector2(0.0, 1.0), col)
	st.generate_normals()
	return st.commit()


static func _add_uv_quad(st: SurfaceTool, p0: Vector3, p1: Vector3, p2: Vector3, p3: Vector3) -> void:
	_quad_raw_uv(st, p0, p1, p2, p3, Vector2(0.0, 0.0), Vector2(1.0, 0.0), Vector2(1.0, 1.0), Vector2(0.0, 1.0))


static func _quad_raw_uv(st: SurfaceTool, p0: Vector3, p1: Vector3, p2: Vector3, p3: Vector3, uv0: Vector2, uv1: Vector2, uv2: Vector2, uv3: Vector2) -> void:
	st.set_uv(uv0); st.add_vertex(p0)
	st.set_uv(uv1); st.add_vertex(p1)
	st.set_uv(uv2); st.add_vertex(p2)
	st.set_uv(uv0); st.add_vertex(p0)
	st.set_uv(uv2); st.add_vertex(p2)
	st.set_uv(uv3); st.add_vertex(p3)


static func _quad_colored_uv(st: SurfaceTool, p0: Vector3, p1: Vector3, p2: Vector3, p3: Vector3, uv0: Vector2, uv1: Vector2, uv2: Vector2, uv3: Vector2, col: Color) -> void:
	st.set_color(col); st.set_uv(uv0); st.add_vertex(p0)
	st.set_color(col); st.set_uv(uv1); st.add_vertex(p1)
	st.set_color(col); st.set_uv(uv2); st.add_vertex(p2)
	st.set_color(col); st.set_uv(uv0); st.add_vertex(p0)
	st.set_color(col); st.set_uv(uv2); st.add_vertex(p2)
	st.set_color(col); st.set_uv(uv3); st.add_vertex(p3)


# ---------- Helper dựng tinh thể sắc cạnh mặt phẳng (CW outward + vertex color tương phản cao) ----------

class _FacetBuilder extends RefCounted:
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var uvs := PackedVector2Array()

	func add_spire(base: Vector3, axis_dir: Vector3, height: float, low_r: float, mid_r: float, sides: int, asym: float, seed_val: int) -> void:
		var rng := RandomNumberGenerator.new()
		rng.seed = seed_val
		var up := axis_dir.normalized()
		var ref := Vector3.RIGHT if absf(up.y) > 0.9 else Vector3.UP
		var sx := up.cross(ref).normalized()
		var sz := sx.cross(up).normalized()

		var low_ring: Array[Vector3] = []
		var mid_ring: Array[Vector3] = []
		var mid_h := height * rng.randf_range(0.42, 0.54)
		for i: int in range(sides):
			var ang := float(i) * TAU / float(sides)
			var j_low := 1.0 + rng.randf_range(-asym, asym)
			var j_mid := 1.0 + rng.randf_range(-asym, asym)
			var radial := sx * cos(ang) + sz * sin(ang)
			low_ring.append(base + radial * (low_r * j_low) - up * 0.04)
			mid_ring.append(base + up * mid_h + radial * (mid_r * j_mid))

		var tip := base + up * height + (sx * rng.randf_range(-0.06, 0.06) + sz * rng.randf_range(-0.06, 0.06)) * height
		for i: int in range(sides):
			var j := (i + 1) % sides
			var side_bright := (i % 2 == 0)
			# CW nhìn từ ngoài: [low_b, mid_b, mid_a], [low_b, mid_a, low_a], [mid_b, tip, mid_a].
			_emit_tri(low_ring[j], mid_ring[j], mid_ring[i], 0.0, 0.48, 0.48, side_bright)
			_emit_tri(low_ring[j], mid_ring[i], low_ring[i], 0.0, 0.48, 0.0, side_bright)
			_emit_tri(mid_ring[j], tip, mid_ring[i], 0.48, 1.0, 0.48, side_bright)

	func add_blade_fin(base: Vector3, axis_dir: Vector3, height: float, width: float, thick: float, seed_val: int) -> void:
		var rng := RandomNumberGenerator.new()
		rng.seed = seed_val
		var up := axis_dir.normalized()
		var sx := up.cross(Vector3.FORWARD).normalized()
		if sx.is_zero_approx():
			sx = Vector3.RIGHT
		var sz := sx.cross(up).normalized()
		# Mặt cắt 6 cạnh dạng lưỡi băng dẹt rộng có sống giữa sắc.
		var low_pts: Array[Vector3] = [
			base + sx * (width * 0.52),
			base + sx * (width * 0.22) + sz * (thick * 0.5),
			base - sx * (width * 0.28) + sz * (thick * 0.46),
			base - sx * (width * 0.56),
			base - sx * (width * 0.24) - sz * (thick * 0.48),
			base + sx * (width * 0.25) - sz * (thick * 0.5),
		]
		var mid_h := height * 0.56
		var mid_pts: Array[Vector3] = [
			base + up * mid_h + sx * (width * 0.42),
			base + up * (mid_h * 1.05) + sx * (width * 0.16) + sz * (thick * 0.38),
			base + up * (mid_h * 0.94) - sx * (width * 0.22) + sz * (thick * 0.34),
			base + up * (mid_h * 0.88) - sx * (width * 0.48),
			base + up * (mid_h * 0.94) - sx * (width * 0.18) - sz * (thick * 0.36),
			base + up * (mid_h * 1.04) + sx * (width * 0.18) - sz * (thick * 0.38),
		]
		var tip := base + up * height + sx * (width * rng.randf_range(0.06, 0.16))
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
		# Chân băng xanh sapphire thẫm ôm nền -> thân xanh điện -> đỉnh băng tuyết trắng sắc.
		var c_base := Color(0.03, 0.17, 0.56, 1.0) if not bright_facet else Color(0.06, 0.28, 0.72, 1.0)
		var c_mid := Color(0.11, 0.56, 0.98, 1.0) if not bright_facet else Color(0.24, 0.76, 1.0, 1.0)
		var c_tip := Color(0.86, 0.98, 1.0, 1.0)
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
