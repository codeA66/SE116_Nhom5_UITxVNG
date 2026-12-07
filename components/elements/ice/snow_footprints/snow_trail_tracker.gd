class_name SnowTrailTracker
extends Node3D
## Ghi vệt di chuyển của Player vào Snow Trail Mask (R8 ImageTexture trượt theo Player)
## để shader sàn Tier 1 khoét lộ đá bo tròn và dựng viền tuyết dày giả lập 3D.

const RAY_MASK: int = 1

@export_group("Snow Trail")
@export var target_material: ShaderMaterial = preload("res://levels/zone_3_ice/tier_3/tier_3_snow_floor_mat.tres")
@export_range(64, 256, 32) var texture_resolution: int = 128
@export_range(16.0, 64.0, 2.0) var area_size: float = 32.0
@export_range(0.3, 2.0, 0.05) var stamp_radius: float = 0.72
@export_range(0.05, 1.0, 0.05) var stamp_spacing: float = 0.18
## Thời gian (s) để rãnh tuyết tự lấp đầy lại; đặt 0 để giữ nguyên vệt trong vùng hoạt động
@export_range(0.0, 60.0, 0.5) var refill_time: float = 12.0
@export_range(0.0, 5.0, 0.1) var min_speed: float = 0.6
@export var skip_material_suffix: String = "ice_wood_bridge_mat.tres"

var _player: CharacterBody3D
var _texel_world_size: float = 0.25
var _origin_texel: Vector2i = Vector2i.ZERO
var _origin_world: Vector2 = Vector2.ZERO
var _buf: PackedByteArray = PackedByteArray()
var _tmp: PackedByteArray = PackedByteArray()
var _img: Image
var _tex: ImageTexture
var _dirty: bool = false
var _has_active_trail: bool = false
var _refill_accum: float = 0.0
var _last_stamp_pos: Vector3 = Vector3.ZERO
var _has_last_stamp: bool = false


func _ready() -> void:
	_init_mask()
	_bind_zone_player()
	set_physics_process(is_instance_valid(_player) or _has_active_trail)


func _exit_tree() -> void:
	if target_material != null:
		target_material.set_shader_parameter(&"trail_active", 0.0)


func stamp_world(world_pos: Vector3, strength: float = 1.0) -> void:
	if _img == null or _tex == null or texture_resolution <= 0:
		return
	if not is_instance_valid(_player) and not _has_active_trail:
		_recenter_on(world_pos)
	var res: int = texture_resolution
	var fx: float = ((world_pos.x - _origin_world.x) / area_size + 0.5) * float(res) - 0.5
	var fz: float = ((world_pos.z - _origin_world.y) / area_size + 0.5) * float(res) - 0.5
	var r_px: float = maxf(stamp_radius / _texel_world_size, 1.0)
	var r_ceil: int = int(ceilf(r_px))
	var x0: int = maxi(int(floorf(fx)) - r_ceil, 0)
	var x1: int = mini(int(ceilf(fx)) + r_ceil, res - 1)
	var z0: int = maxi(int(floorf(fz)) - r_ceil, 0)
	var z1: int = mini(int(ceilf(fz)) + r_ceil, res - 1)

	var changed: bool = false
	var clamped_strength: float = clampf(strength, 0.0, 1.0)
	for py: int in range(z0, z1 + 1):
		var dz: float = float(py) - fz
		for px: int in range(x0, x1 + 1):
			var dx: float = float(px) - fx
			var dist_n: float = sqrt(dx * dx + dz * dz) / r_px
			if dist_n >= 1.0:
				continue
			var t: float = clampf((dist_n - 0.30) / 0.70, 0.0, 1.0)
			var falloff: float = 1.0 - t * t * (3.0 - 2.0 * t)
			var val: int = clampi(int(roundf(255.0 * falloff * clamped_strength)), 0, 255)
			var idx: int = py * res + px
			if val > _buf[idx]:
				_buf[idx] = val
				changed = true

	if changed:
		_has_active_trail = true
		_dirty = true
		_upload_if_dirty()
		set_physics_process(true)


func clear_trail() -> void:
	_buf.fill(0)
	_has_active_trail = false
	_refill_accum = 0.0
	_has_last_stamp = false
	_dirty = true
	_upload_if_dirty()
	set_physics_process(is_instance_valid(_player))


func has_active_trail() -> bool:
	return _has_active_trail


func _physics_process(delta: float) -> void:
	_update_refill(delta)
	_update_player_trail()
	_upload_if_dirty()
	if not is_instance_valid(_player) and not _has_active_trail:
		set_physics_process(false)


func _init_mask() -> void:
	var res: int = maxi(texture_resolution, 32)
	texture_resolution = res
	_texel_world_size = area_size / float(res)
	var total: int = res * res
	_buf.resize(total)
	_buf.fill(0)
	_tmp.resize(total)
	_tmp.fill(0)

	_img = Image.create_from_data(res, res, false, Image.FORMAT_R8, _buf)
	_tex = ImageTexture.create_from_image(_img)
	_sync_material_params()


func _bind_zone_player() -> void:
	var parent_node: Node = get_parent()
	if parent_node != null:
		_player = parent_node.get_node_or_null(^"Player") as CharacterBody3D
		if parent_node is ZoneRoot:
			var zr: ZoneRoot = parent_node as ZoneRoot
			if not zr.player_spawned.is_connected(_on_player_spawned):
				zr.player_spawned.connect(_on_player_spawned)
	if not is_instance_valid(_player) and is_inside_tree():
		_player = get_tree().get_first_node_in_group(&"player") as CharacterBody3D
	if is_instance_valid(_player):
		_recenter_on(_player.global_position)


func _on_player_spawned(p: Player) -> void:
	_player = p
	_has_last_stamp = false
	_recenter_on(p.global_position)
	set_physics_process(true)


func _recenter_on(pos: Vector3) -> void:
	var next_texel := Vector2i(roundi(pos.x / _texel_world_size), roundi(pos.z / _texel_world_size))
	var shift := next_texel - _origin_texel
	if shift == Vector2i.ZERO:
		return
	var res: int = texture_resolution
	if absi(shift.x) >= res or absi(shift.y) >= res:
		_buf.fill(0)
		_has_active_trail = false
	else:
		_tmp.fill(0)
		var any_nz: bool = false
		for y: int in range(res):
			var sy: int = y + shift.y
			if sy < 0 or sy >= res:
				continue
			var dst_row: int = y * res
			var src_row: int = sy * res
			for x: int in range(res):
				var sx: int = x + shift.x
				if sx < 0 or sx >= res:
					continue
				var v: int = _buf[src_row + sx]
				if v > 0:
					_tmp[dst_row + x] = v
					any_nz = true
		var swap: PackedByteArray = _buf
		_buf = _tmp
		_tmp = swap
		_has_active_trail = any_nz

	_origin_texel = next_texel
	_origin_world = Vector2(float(next_texel.x), float(next_texel.y)) * _texel_world_size
	_dirty = true
	_sync_material_params()


func _update_refill(delta: float) -> void:
	if not _has_active_trail or refill_time <= 0.0:
		return
	_refill_accum += (255.0 / refill_time) * delta
	if _refill_accum < 1.0:
		return
	var dec: int = int(floorf(_refill_accum))
	_refill_accum -= float(dec)
	var any_nz: bool = false
	for i: int in range(_buf.size()):
		var v: int = _buf[i]
		if v <= 0:
			continue
		var nv: int = maxi(v - dec, 0)
		_buf[i] = nv
		if nv > 0:
			any_nz = true
	_has_active_trail = any_nz
	_dirty = true


func _update_player_trail() -> void:
	if not is_instance_valid(_player):
		return
	var cur := _player.global_position
	_recenter_on(cur)
	if not _player.is_on_floor():
		_has_last_stamp = false
		return
	var speed := Vector2(_player.velocity.x, _player.velocity.z).length()
	if speed < min_speed:
		return
	if _has_last_stamp:
		var dx: float = cur.x - _last_stamp_pos.x
		var dz: float = cur.z - _last_stamp_pos.z
		if dx * dx + dz * dz < stamp_spacing * stamp_spacing:
			return
	if _is_on_snow_floor(cur):
		stamp_world(cur, 1.0)
	_last_stamp_pos = cur
	_has_last_stamp = true


func _is_on_snow_floor(pos: Vector3) -> bool:
	if get_world_3d() == null:
		return true
	var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	if space == null:
		return true
	var query := PhysicsRayQueryParameters3D.create(
		pos + Vector3(0.0, 0.35, 0.0),
		pos + Vector3(0.0, -0.75, 0.0),
		RAY_MASK
	)
	var hit: Dictionary = space.intersect_ray(query)
	if hit.is_empty():
		return false
	var normal: Vector3 = hit["normal"] as Vector3
	if normal.y < 0.7:
		return false
	var collider: Object = hit.get("collider")
	if collider is Node and not skip_material_suffix.is_empty():
		var mesh_inst: MeshInstance3D = (collider as Node).get_node_or_null(^"MeshInstance3D") as MeshInstance3D
		if mesh_inst != null and mesh_inst.material_override != null:
			if mesh_inst.material_override.resource_path.ends_with(skip_material_suffix):
				return false
	return true


func _sync_material_params() -> void:
	if target_material == null:
		return
	target_material.set_shader_parameter(&"trail_tex", _tex)
	target_material.set_shader_parameter(&"trail_origin", _origin_world)
	target_material.set_shader_parameter(&"trail_size", area_size)
	target_material.set_shader_parameter(&"trail_active", 1.0)


func _upload_if_dirty() -> void:
	if not _dirty or _img == null or _tex == null:
		return
	_img.set_data(texture_resolution, texture_resolution, false, Image.FORMAT_R8, _buf)
	_tex.update(_img)
	_dirty = false
