class_name LoadingStyle
extends Resource
## Một kiểu màn tải có tranh cho một khu: tranh, màu thanh tiến trình, hạt bay. Khu mới chỉ cần thêm file .tres vào
## LoadingScreen.styles, không sửa code. Lớp con (WindLoadingStyle, FireLoadingStyle) thêm nhân vật chạy ngang.
## Lớp gốc dùng một mình = tranh động không có nhân vật (hiệu ứng nằm trong art_material).

@export var zone: ZoneData
@export var art: Texture2D
## Shader làm tranh chuyển động (mỗi khu một shader riêng)
@export var art_material: ShaderMaterial
@export var progress_color: Color = Color.WHITE
## Số %: tranh nhạt dùng chữ mực viền giấy, tranh tối dùng chữ sáng viền tối
@export var percent_color: Color = Color.WHITE
@export var percent_outline: Color = Color(0.0, 0.0, 0.0, 0.8)

@export_group("Hạt")
@export var particle_color: Color = Color.WHITE
## Tốc độ hạt (min, max), px/s
@export var particle_speed: Vector2 = Vector2(40.0, 90.0)
## Tâm vùng sinh hạt, tính theo tỉ lệ khung hình
@export var particle_origin: Vector2 = Vector2(0.5, 0.5)
## Nửa kích thước vùng sinh hạt, tính theo tỉ lệ khung hình
@export var particle_extents: Vector2 = Vector2(0.5, 0.4)
@export var particle_direction: Vector2 = Vector2.UP
@export var particle_gravity: Vector2 = Vector2.ZERO
@export_range(0.0, 180.0, 1.0) var particle_spread: float = 30.0


func owns_scene(path: String) -> bool:
	return zone != null and zone.owns_scene(path)


## Gọi khi màn tải hiện; lớp con bật nhân vật / lớp sương
func begin(screen: LoadingScreen) -> void:
	screen.traveler.visible = false
	screen.mist.visible = false


## Gọi mỗi frame khi màn tải đang hiện. drawn / origin: kích thước và góc trên trái của tranh sau khi phủ khung
func update(_screen: LoadingScreen, _elapsed: float, _drawn: Vector2, _origin: Vector2) -> void:
	pass
