# Wind Ruins Cloud Backdrop Kit

Bộ 5 module kiến trúc silhouette + cờ đỏ bay gió siêu nhẹ dùng làm cảnh nền thành cổ trôi nổi giữa biển mây (`CloudRuinsBackdrop` trong `tier_1.tscn`, `tier_2.tscn`, `tier_3.tscn`).

- **Thiết kế tối ưu WebGL2 & Mobile:** không texture, không collider, tắt bóng (`cast_shadow = OFF`), dùng chung 1 material opaque unshaded `res://assets/materials/map_wind/cloud_ruin_silhouette.tres` cho 4 module đá và `res://assets/materials/map_wind/cloud_ruin_banner.tres` cho dải cờ đỏ bay gió, vẽ gộp qua `MultiMeshInstance3D`.
- **File gốc Blender (ngoài repo):** `d:\Godot project\wind_cloud_ruins_src\wind_cloud_ruins_kit.blend`.

| File | Công dụng |
|---|---|
| `ruin_spire_cluster.glb` | Cụm tháp nhọn lâu đài gió dáng gothic nhiều tầng |
| `ruin_aqueduct_arch.glb` | Nhịp cầu vòm cổ xuyên mây (có nhịp vỡ ở đầu) |
| `ruin_floating_cliff.glb` | Đế đảo đá đáy nhọn trôi nổi kèm mảnh đá bay lơ lửng |
| `ruin_broken_arch.glb` | Cổng vòm nhọn vỡ & hàng trụ gãy tầm trung |
| `ruin_bridge_banner.glb` | Đôi dải cờ đỏ rách treo dưới cầu/vòm, bay phấp phới bằng vertex shader |
