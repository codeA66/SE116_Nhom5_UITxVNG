class_name FireLoadingStyle
extends LoadingStyle
## Màn tải map Lửa: xe goòng chạy ngang đường ray, bánh xe quay theo quãng đường.

@export var cart: Texture2D
@export var wheel_material: ShaderMaterial
@export var crossing_time: float = 5.1
## Độ cao đường ray theo tỉ lệ chiều cao tranh
@export var track_height: float = 0.752
@export var cart_height: float = 0.23


func begin(screen: LoadingScreen) -> void:
	screen.traveler.visible = true
	screen.traveler.modulate.a = 1.0
	screen.traveler.texture = cart
	screen.traveler.material = wheel_material
	screen.mist.visible = false


func update(screen: LoadingScreen, elapsed: float, drawn: Vector2, origin: Vector2) -> void:
	var traveler: Sprite2D = screen.traveler
	var cycle: float = fposmod(elapsed / crossing_time + 0.24, 1.0)
	var x: float = lerpf(-0.18, 1.18, cycle)
	var sprite_height: float = drawn.y * cart_height
	var bounce: float = pow(absf(sin(elapsed * 8.0)), 3.0)
	traveler.scale = Vector2.ONE * sprite_height / cart.get_height()
	traveler.position = origin + drawn * Vector2(x, track_height) - Vector2(0.0, sprite_height * 0.5 + bounce * drawn.y * 0.009)
	traveler.rotation = bounce * 0.024
	wheel_material.set_shader_parameter(&"angle", (x + 0.18) * drawn.x / (sprite_height * 0.128))
