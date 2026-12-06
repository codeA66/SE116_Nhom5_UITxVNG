class_name WindLoadingStyle
extends LoadingStyle
## Màn tải map Gió: cáo cưỡi gió đi trên cầu, máy quay trôi, sương che chỗ nối vòng lặp.

@export var rider: Texture2D
@export var rider_material: ShaderMaterial
@export var mist_material: ShaderMaterial
@export var walk_frames: int = 4
@export var crossing_time: float = 6.5
@export var walk_frame_time: float = 0.13
@export var path_start: Vector2 = Vector2(0.24, 0.85)
@export var path_end: Vector2 = Vector2(0.70, 0.493)
## Chiều cao nhân vật (đầu cầu, cuối cầu) theo tỉ lệ chiều cao tranh
@export var rider_height: Vector2 = Vector2(0.27, 0.105)

var _atlas: AtlasTexture = AtlasTexture.new()


func begin(screen: LoadingScreen) -> void:
	_atlas.atlas = rider
	screen.traveler.visible = true
	screen.traveler.modulate.a = 1.0
	screen.traveler.texture = _atlas
	screen.traveler.material = rider_material
	screen.mist.visible = true
	screen.mist.material = mist_material


func update(screen: LoadingScreen, elapsed: float, drawn: Vector2, origin: Vector2) -> void:
	var traveler: Sprite2D = screen.traveler
	var cycle: float = fposmod(elapsed / crossing_time + 0.13, 1.0)
	var frame_width: float = rider.get_width() / float(walk_frames)
	var frame: int = int(elapsed / walk_frame_time) % walk_frames
	var region: Rect2 = Rect2(frame_width * frame, 0.0, frame_width, rider.get_height())
	if _atlas.region != region:
		_atlas.region = region
		rider_material.set_shader_parameter(&"frame_origin", float(frame) / walk_frames)
	var travel: float = 1.0 - pow(1.0 - cycle, 1.5)
	var position_uv: Vector2 = path_start.lerp(path_end, travel)
	var camera: float = sin(elapsed * 0.62)
	art_material.set_shader_parameter(&"camera_drift", camera)
	var bridge_depth: float = smoothstep(0.37, 0.92, position_uv.y)
	position_uv.x += camera * lerpf(0.006, 0.023, bridge_depth)
	var sprite_height: float = drawn.y * lerpf(rider_height.x, rider_height.y, travel)
	var bob: float = absf(sin(elapsed * PI / (2.0 * walk_frame_time))) * sprite_height * 0.017
	traveler.scale = Vector2.ONE * sprite_height / rider.get_height()
	traveler.position = origin + drawn * position_uv - Vector2(0.0, sprite_height * 0.5 + bob)
	traveler.rotation = 0.0
	traveler.modulate.a = smoothstep(0.0, 0.12, cycle) * (1.0 - smoothstep(0.76, 0.99, cycle))
	mist_material.set_shader_parameter(&"travel_phase", cycle)
