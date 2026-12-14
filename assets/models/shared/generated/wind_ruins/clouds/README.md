# Wind Cloud Puff 3D Kit

Bộ 2 cụm mây cumulus 3D khối bông siêu nhẹ (`<= 260` tris/mẫu, 0 collider, tắt bóng) dùng qua `MultiMeshInstance3D` (`CloudBanks`, `CloudWisps`) trên 3 tier Map Gió.

- **Tối ưu WebGL2 & Mobile:** 100% `opaque`, `unshaded`, 0 `instance uniform`, không alpha overdraw, chỉ dùng chung 1 shader/material `res://assets/materials/map_wind/cloud_sea/cloud_puff_3d.tres`.
- **File gốc Blender (ngoài repo):** `d:\Godot project\wind_cloud_ruins_src\wind_cloud_puffs.blend`.

| File | Công dụng |
|---|---|
| `cloud_puff_bank.glb` | Cụm mây khối lớn ôm mép vực và chân tháp cổ |
| `cloud_puff_wisp.glb` | Cụm mây nhỏ thuôn dài trôi nổi rìa mây và cầu vòm |
