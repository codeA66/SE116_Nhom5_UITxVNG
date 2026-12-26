class_name RopeTarget
extends Node3D
## Gắn vào thứ bị dây chạm tới (quái, quả cầu). Chủ nhân nghe signal và tự quyết định ngã, lăn hay chặn dây.

## normal: hướng dây đẩy (ngang, đã chuẩn hoá). speed: tốc độ dây theo hướng đó. depth: phần dây lấn vào
@warning_ignore("unused_signal")
signal touched(normal: Vector3, speed: float, depth: float)

@export var radius: float = 0.6
@export var enabled: bool = true
