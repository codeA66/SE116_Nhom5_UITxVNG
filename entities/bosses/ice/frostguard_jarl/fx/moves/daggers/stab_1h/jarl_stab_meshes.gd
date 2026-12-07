class_name JarlStabMeshes
extends RefCounted
## Bộ mesh chuyên dụng cho chiêu ném dao 1H_stab:
## 1) Vỏ nón xé gió + cánh vệt tốc độ cao ôm theo mũi dao bay,
## 2) Dây năng lượng kéo chéo chữ X nhìn rõ từ mọi góc camera,
## 3) Ngọn băng đâm xuyên chính (đỉnh nằm CHÍNH XÁC tại local (0, 1, 0) để snap tâm thân cáo không lệch!).

static var _wind_cone: ArrayMesh
static var _tether_cross: ArrayMesh
static var _impale_spire: ArrayMesh


static func get_dagger_slipstream_mesh() -> ArrayMesh:
	if _wind_cone == null:
		_wind_cone = _build_dagger_slipstream()
	return _wind_cone


static func get_tether_cross_mesh() -> ArrayMesh:
	if _tether_cross == null:
		_tether_cross = _build_tether_cross()
	return _tether_cross


## Ngọn băng đâm xuyên có đỉnh CHÍNH XÁC tại local (0, 1, 0) kèm 3 gai phụ vát cạnh quanh chân.
## Khi đặt node tại base_pos và xoay basis theo góc nghiêng chéo + scale Y = height,
## đỉnh thực tế trong world luôn bằng: base_pos + rot_basis * Vector3(0, height, 0).
static func get_angled_impale_spire_mesh() -> ArrayMesh:
	if _impale_spire == null:
		_impale_spire = _build_angled_impale_spire()
	return _impale_spire


## Nón xé gió thuôn nhọn dọc +Z (mũi tại z = +1.35 ứng UV.y = 1, đuôi tại z = -2.85 ứng UV.y = 0)
## kèm 2 cánh vệt ngang-đứng để nhìn cực kỳ sắc nét từ góc camera 45 độ.
static func _build_dagger_slipstream() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	const SIDES: int = 12
	var z_pts: Array[float] = [-2.85, -1.65, -0.45, 0.55, 1.28]
	var r_pts: Array[float] = [0.68, 0.56, 0.44, 0.28, 0.04]
	var v_pts: Array[float] = [0.0, 0.30, 0.62, 0.85, 1.0]
	for ring_i: int in range(z_pts.size() - 1):
		var z0 := z_pts[ring_i]
		var z1 := z_pts[ring_i + 1]
		var r0 := r_pts[ring_i]
		var r1 := r_pts[ring_i + 1]
		var v0 := v_pts[ring_i]
		var v1 := v_pts[ring_i + 1]
		for k: int in range(SIDES):
			var u0 := float(k) / float(SIDES)
			var u1 := float(k + 1) / float(SIDES)
			var a0 := u0 * TAU
			var a1 := u1 * TAU
			var p00 := Vector3(cos(a0) * r0, sin(a0) * r0, z0)
			var p10 := Vector3(cos(a1) * r0, sin(a1) * r0, z0)
			var p11 := Vector3(cos(a1) * r1, sin(a1) * r1, z1)
			var p01 := Vector3(cos(a0) * r1, sin(a0) * r1, z1)
			_quad_uv(st, p00, p10, p11, p01, Vector2(u0, v0), Vector2(u1, v0), Vector2(u1, v1), Vector2(u0, v1))

	# Hai cánh vệt băng ngang + đứng kéo dài phía sau giúp nhìn rõ vệt bay ở tốc độ cao 40 m/s.
	_quad_uv(st, Vector3(-0.78, 0.0, -3.4), Vector3(0.78, 0.0, -3.4), Vector3(0.18, 0.0, 1.15), Vector3(-0.18, 0.0, 1.15),
		Vector2(0.0, 0.0), Vector2(1.0, 0.0), Vector2(1.0, 1.0), Vector2(0.0, 1.0))
	_quad_uv(st, Vector3(0.0, -0.68, -3.4), Vector3(0.0, 0.68, -3.4), Vector3(0.0, 0.16, 1.15), Vector3(0.0, -0.16, 1.15),
		Vector2(0.0, 0.0), Vector2(1.0, 0.0), Vector2(1.0, 1.0), Vector2(0.0, 1.0))
	st.generate_normals()
	return st.commit()


## 2 mặt phẳng chéo chữ X dọc trục Y (-0.5 -> +0.5, UV.y = 0 ở đầu dao -> 1 ở tay gấu).
static func _build_tether_cross() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var hw := 0.24
	_quad_uv(st, Vector3(-hw, -0.5, 0.0), Vector3(hw, -0.5, 0.0), Vector3(hw, 0.5, 0.0), Vector3(-hw, 0.5, 0.0),
		Vector2(0.0, 0.0), Vector2(1.0, 0.0), Vector2(1.0, 1.0), Vector2(0.0, 1.0))
	_quad_uv(st, Vector3(0.0, -0.5, -hw), Vector3(0.0, -0.5, hw), Vector3(0.0, 0.5, hw), Vector3(0.0, 0.5, -hw),
		Vector2(0.0, 0.0), Vector2(1.0, 0.0), Vector2(1.0, 1.0), Vector2(0.0, 1.0))
	st.generate_normals()
	return st.commit()


static func _build_angled_impale_spire() -> ArrayMesh:
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var uvs := PackedVector2Array()

	# Thân mũi băng chính 6 mặt vát sắc có đỉnh CHÍNH XÁC tại (0, 1, 0) để cáo snap không lệch 1mm.
	_append_exact_spire(verts, normals, colors, uvs, Vector3.ZERO, Vector3.UP, 1.0, 0.44, 0.29, 6, true, 501)
	# 3 gai phụ vát thấp hơn ôm quanh chân tạo cảm giác trụ băng đâm vỡ mặt đất.
	_append_exact_spire(verts, normals, colors, uvs, Vector3(0.24, 0.0, 0.14), Vector3(0.36, 0.90, 0.22), 0.54, 0.24, 0.16, 5, false, 502)
	_append_exact_spire(verts, normals, colors, uvs, Vector3(-0.24, 0.0, -0.10), Vector3(-0.38, 0.90, -0.18), 0.46, 0.22, 0.14, 5, false, 503)
	_append_exact_spire(verts, normals, colors, uvs, Vector3(0.04, 0.0, -0.26), Vector3(0.10, 0.72, -0.68), 0.30, 0.20, 0.12, 4, false, 504)

	var arrs: Array = []
	arrs.resize(Mesh.ARRAY_MAX)
	arrs[Mesh.ARRAY_VERTEX] = verts
	arrs[Mesh.ARRAY_NORMAL] = normals
	arrs[Mesh.ARRAY_COLOR] = colors
	arrs[Mesh.ARRAY_TEX_UV] = uvs
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrs)
	return mesh


static func _append_exact_spire(
	verts: PackedVector3Array,
	normals: PackedVector3Array,
	colors: PackedColorArray,
	uvs: PackedVector2Array,
	base: Vector3,
	axis_dir: Vector3,
	height: float,
	low_r: float,
	mid_r: float,
	sides: int,
	exact_center_tip: bool,
	seed_val: int
) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_val
	var up := axis_dir.normalized()
	var ref := Vector3.RIGHT if absf(up.y) > 0.9 else Vector3.UP
	var sx := up.cross(ref).normalized()
	var sz := sx.cross(up).normalized()

	var low_ring: Array[Vector3] = []
	var mid_ring: Array[Vector3] = []
	var mid_h := height * 0.58
	for i: int in range(sides):
		var ang := float(i) * TAU / float(sides)
		var jl := 1.0 + rng.randf_range(-0.14, 0.14)
		var jm := 1.0 + rng.randf_range(-0.14, 0.14)
		var rad := sx * cos(ang) + sz * sin(ang)
		low_ring.append(base + rad * (low_r * jl) - up * 0.05)
		mid_ring.append(base + up * mid_h + rad * (mid_r * jm))

	var tip := base + up * height
	if not exact_center_tip:
		tip += (sx * rng.randf_range(-0.05, 0.05) + sz * rng.randf_range(-0.05, 0.05)) * height

	for i: int in range(sides):
		var j := (i + 1) % sides
		var bright := (i % 2 == 0)
		_emit_tri(verts, normals, colors, uvs, low_ring[j], mid_ring[j], mid_ring[i], 0.0, 0.48, 0.48, bright)
		_emit_tri(verts, normals, colors, uvs, low_ring[j], mid_ring[i], low_ring[i], 0.0, 0.48, 0.0, bright)
		_emit_tri(verts, normals, colors, uvs, mid_ring[j], tip, mid_ring[i], 0.48, 1.0, 0.48, bright)


static func _emit_tri(
	verts: PackedVector3Array,
	normals: PackedVector3Array,
	colors: PackedColorArray,
	uvs: PackedVector2Array,
	p0: Vector3,
	p1: Vector3,
	p2: Vector3,
	h0: float,
	h1: float,
	h2: float,
	bright: bool
) -> void:
	var n := (p2 - p0).cross(p1 - p0).normalized()
	if n.is_zero_approx():
		n = Vector3.UP
	var c_base := Color(0.03, 0.17, 0.56, 1.0) if not bright else Color(0.06, 0.28, 0.72, 1.0)
	var c_mid := Color(0.11, 0.56, 0.98, 1.0) if not bright else Color(0.24, 0.76, 1.0, 1.0)
	var c_tip := Color(0.88, 0.99, 1.0, 1.0)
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


static func _quad_uv(st: SurfaceTool, p0: Vector3, p1: Vector3, p2: Vector3, p3: Vector3, uv0: Vector2, uv1: Vector2, uv2: Vector2, uv3: Vector2) -> void:
	st.set_uv(uv0); st.add_vertex(p0)
	st.set_uv(uv1); st.add_vertex(p1)
	st.set_uv(uv2); st.add_vertex(p2)
	st.set_uv(uv0); st.add_vertex(p0)
	st.set_uv(uv2); st.add_vertex(p2)
	st.set_uv(uv3); st.add_vertex(p3)
