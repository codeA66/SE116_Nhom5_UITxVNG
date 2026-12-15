class_name PyralonP3BurstVfx
extends Node3D
## Một làn sóng xung kích năng lượng mặt trời vàng duy nhất khi Pyralon bung lực Phase 3:
## vành sóng tỏa ngang vòm nhẹ quanh thân (lõm rỗng giữa để lộ rõ silhouette cánh bung, không tạo khối cầu đục).

const BURST_SHADER := preload("res://entities/bosses/fire/pyralon/phase_three/vfx/pyralon_p3_burst.gdshader")

static var _shared_wave: ArrayMesh

var _wave: MeshInstance3D
var _mat: ShaderMaterial
var _age: float = -1.0
var _duration: float = 0.88
var _start_radius: float = 1.2
var _max_radius: float = 11.5


func _ready() -> void:
	top_level = true
	visible = false
	set_process(false)
	set_physics_process(false)
	_ensure_shared_mesh()
	_mat = ShaderMaterial.new()
	_mat.shader = BURST_SHADER
	_mat.set_shader_parameter(&"progress", 0.0)

	_wave = MeshInstance3D.new()
	_wave.name = &"SolarBurstWave"
	_wave.mesh = _shared_wave
	_wave.material_override = _mat
	_wave.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_wave.extra_cull_margin = 4.0
	add_child(_wave)


func play(center: Vector3, max_radius: float = 11.5, duration: float = 0.88) -> void:
	global_position = center
	_start_radius = 1.2
	_max_radius = maxf(max_radius, 3.0)
	_duration = maxf(duration, 0.25)
	_age = 0.0
	visible = true
	set_process(true)
	_apply_progress(0.0)


func stop() -> void:
	_age = -1.0
	visible = false
	set_process(false)


func set_preview_progress(center: Vector3, t: float) -> void:
	global_position = center
	visible = true
	_apply_progress(clampf(t, 0.0, 1.0))


func _process(delta: float) -> void:
	if _age < 0.0:
		set_process(false)
		return
	_age += delta
	var t := clampf(_age / _duration, 0.0, 1.0)
	_apply_progress(t)
	if t >= 1.0:
		stop()


func _apply_progress(t: float) -> void:
	var ease_out := 1.0 - pow(1.0 - t, 3.0)
	var r := lerpf(_start_radius, _max_radius, ease_out)
	var vertical := lerpf(1.15, 0.72, t)
	if _wave != null:
		_wave.scale = Vector3(r, vertical, r)
		_wave.rotation.y = t * 1.15
	if _mat != null:
		_mat.set_shader_parameter(&"progress", t)


static func _ensure_shared_mesh() -> void:
	if _shared_wave != null:
		return
	var segs := 44
	var rings := 7
	var inner_r := 0.38
	var outer_r := 1.0
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var verts: Array[Vector3] = []
	var uvs: Array[Vector2] = []
	for ring: int in rings + 1:
		var rt := float(ring) / float(rings)
		var rad := lerpf(inner_r, outer_r, rt)
		# Vòm sóng hơi cong lên rồi vuốt nhẹ ở rìa ngoài để đẹp từ mọi góc camera trên xuống & ngang.
		var y_off := sin(rt * PI) * 0.42 - rt * 0.10
		for seg: int in segs + 1:
			var u := float(seg) / float(segs)
			var ang := u * TAU
			verts.append(Vector3(cos(ang) * rad, y_off, sin(ang) * rad))
			uvs.append(Vector2(u, rt))

	var stride := segs + 1
	for ring: int in rings:
		for seg: int in segs:
			var i0 := ring * stride + seg
			var i1 := i0 + 1
			var i2 := (ring + 1) * stride + seg
			var i3 := i2 + 1
			st.set_uv(uvs[i0])
			st.add_vertex(verts[i0])
			st.set_uv(uvs[i2])
			st.add_vertex(verts[i2])
			st.set_uv(uvs[i1])
			st.add_vertex(verts[i1])

			st.set_uv(uvs[i1])
			st.add_vertex(verts[i1])
			st.set_uv(uvs[i2])
			st.add_vertex(verts[i2])
			st.set_uv(uvs[i3])
			st.add_vertex(verts[i3])

	st.generate_normals()
	_shared_wave = st.commit()
