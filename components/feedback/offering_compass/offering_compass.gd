class_name OfferingCompass
extends Node3D
## Một chỉ báo cho mỗi phần thưởng đã đáp đất; các hướng giống nhau được phép chồng lên nhau.
@export var targets: Array[OfferingBanana] = []
@export var pulse_speed: float = 7.0
@export var pulse_distance: float = 0.07
var _arrows: Array[Node3D] = []
var _clock: float = 0.0
var _player: Node3D

static var _shared_gold: StandardMaterial3D
static var _shared_black: StandardMaterial3D
static var _shared_halo: StandardMaterial3D
static var _shared_inside: ArrayMesh
static var _shared_outline: ArrayMesh
static var _shared_glow: ArrayMesh

func _ready() -> void:
	_player = get_parent() as Node3D
	top_level = true
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	for index: int in targets.size():
		var arrow: Node3D = create_chevron_arrow("To_"+targets[index].name, 0.034 + index * 0.004)
		add_child(arrow)
		_arrows.append(arrow); targets[index].navigation_changed.connect(_refresh)
	_refresh()


static func create_chevron_arrow(node_name: String, y_offset: float = 0.034) -> Node3D:
	if _shared_gold == null:
		_shared_gold = _material(Color("ffe92a"))
		_shared_black = _material(Color("14140e"))
		_shared_halo = _material(Color(1,0.86,0.05,0.14)); _shared_halo.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_shared_inside = _chevrons(0.024)
		_shared_outline = _chevrons(0.038)
		_shared_glow = _chevrons(0.067)
	var arrow: Node3D = Node3D.new(); arrow.name = node_name
	var meshes: Array[ArrayMesh] = [_shared_glow, _shared_outline, _shared_inside]
	var materials: Array[StandardMaterial3D] = [_shared_halo, _shared_black, _shared_gold]
	for layer: int in 3:
		var visual: MeshInstance3D = MeshInstance3D.new()
		visual.mesh = meshes[layer]
		visual.material_override = materials[layer]
		visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		visual.position.y = y_offset + layer * 0.001
		arrow.add_child(visual)
	return arrow

func _refresh() -> void:
	var any: bool = false
	for index: int in targets.size():
		var item: OfferingBanana = targets[index]
		var active: bool = is_instance_valid(item) and item.was_rewarded and item.available and item.location == OfferingBanana.Location.WORLD
		_arrows[index].visible = active; any = any or active
	set_process(any)

func _process(delta: float) -> void:
	_clock += delta
	global_position = _player.get_global_transform_interpolated().origin
	for index: int in _arrows.size():
		var arrow: Node3D = _arrows[index]
		if not arrow.visible: continue
		var offset: Vector3 = targets[index].global_position-global_position; offset.y = 0
		var direction: Vector3 = offset.normalized()
		arrow.rotation.y = atan2(direction.x,direction.z)
		arrow.position = direction*sin(_clock*pulse_speed)*pulse_distance

static func _material(color: Color) -> StandardMaterial3D:
	var material: StandardMaterial3D = StandardMaterial3D.new(); material.albedo_color = color
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; material.cull_mode = BaseMaterial3D.CULL_DISABLED
	if color.r>0.5:
		material.emission_enabled = true; material.emission = Color(color.r,color.g,color.b); material.emission_energy_multiplier = 0.25
	return material

static func _chevrons(thickness: float) -> ArrayMesh:
	var surface: SurfaceTool = SurfaceTool.new(); surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for line: int in 3:
		var width: float = 0.32-float(line)*0.055
		var base: float = 0.45+float(line)*0.23
		for segment: int in 16:
			var u: float = -1.0+float(segment)/8.0
			var v: float = u+0.125
			var a: Vector3 = Vector3(u*width,0,base+0.26*(1-absf(u)))
			var b: Vector3 = Vector3(v*width,0,base+0.26*(1-absf(v)))
			var normal: Vector3 = Vector3(-(b.z-a.z),0,b.x-a.x).normalized()*thickness
			for vertex: Vector3 in [a-normal,b-normal,b+normal,a-normal,b+normal,a+normal]: surface.add_vertex(vertex*1.16)
	surface.generate_normals(); return surface.commit()
