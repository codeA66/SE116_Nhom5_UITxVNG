# Bộ Kit Model Map Băng — Pháo Đài Tuyết (`assets/models/map_ice/fortress_kit/`)

Bộ kit 30 module low-poly vertex-color cho **Map Băng (Gói 4: Pháo Đài + Hồ Băng)**, dựng qua Blender 5.2.3 LTS MCP và kiểm định trên Godot 4.7.2 (`gl_compatibility`).

- **Tệp nguồn `.blend` (ngoài project):** `C:\Users\thinh\Desktop\DoAn\VNG\DoAnVNG\IceMap\` (`kit_common.py`, `ground_walls.blend`, `structures.blend`, `mechanics.blend`, `props.blend`).
- **Quy cách & Import:** [ice_fortress_kit.md](file:///c:/Users/thinh/Desktop/DoAn/VNG/DoAnVNG/SE116/SE116_Nhom5_UITxVNG/docs/map_ice/ice_fortress_kit.md), [ice_vertex_color.tres](res://assets/models/map_ice/fortress_kit/shared/ice_vertex_color.tres), [ice_import.gd](res://assets/models/map_ice/fortress_kit/shared/ice_import.gd).

## 1. Tham khảo nghệ thuật

- **Death's Door** (*Castle Lockstone*, *Old Watchtowers*): pháo đài đá cổ phủ tuyết góc nhìn top-down 3/4, dùng lò lửa ấm để dẫn hướng giữa nền lạnh.
- **Tunic** (*The Mountain Door*): nhân vật cáo cam trong môi trường low-poly sắc cạnh; nền ít nhiễu chi tiết, tường tối hơn sàn.
- **Hyper Light Drifter** (*North Mountain*): khối hình học cứng kết hợp tinh thể băng nhọn, điểm sáng cyan nổi bật trên nền tối.

## 2. Bảng màu & Độ sáng đo thực tế (Camera 38 m, `ice_lighting.tscn`)

| Thành phần | Màu sRGB (Blender linear) | Luminance đo trên ảnh (`Color.get_luminance()`) |
|---|---|---|
| Sàn đá phủ tuyết (`stone_floor` / `_alt`) | `#6B7E91` / `#617488` | **0.386** (tông sáng tuyết, tách rõ Foxy cam & vệt chém trắng ngà) |
| Tường pháo đài (`stone_wall` / `_dark`) | `#3B4B5E` / `#2B384A` | **0.140** (tối hơn sàn 0.246 để khóa đường biên) |
| Băng trơn (`ice_slip` / `_hi`) | `#589EC0` / `#74BAD8` | **0.619** |
| Tuyết sâu (`snow_bright` / `_mid` / `_shadow`) | `#9CB8D1` / `#86A4BF` / `#6D8BA6` | **0.818** (sáng tuyết, không cháy HDR bloom) |
| Sàn & tường phòng thật (`Tier 1 Hub` 38 m, shader procedural) | `ice_fortress_floor.gdshader` + `ice_fortress_wall.gdshader` | Sàn gạch đều `0.506`, tường gạch tuyết `0.142` |
| Phát sáng lạnh (`Ice_Glow_Cold`) | `#5CF0FF` (energy `1.1`) | — |
| Phát sáng ấm (`Ice_Glow_Warm`) | Albedo `#E86014`, Emission `#FF7820` (energy `1.15`) | Chỉ dùng cho `warm_brazier` |

## 3. Danh sách 30 Model thực tế (đo từ `.glb` trong Godot)

| Nhóm | Tên model | Kích thước XYZ (m) | Tam giác |
|---|---|---|---|
| `ground/` | `floor_stone_2m` | 2.00 × 0.30 × 2.00 | 22 |
| `ground/` | `floor_stone_4m` | 4.00 × 0.30 × 4.00 | 58 |
| `ground/` | `floor_ice_slippery_4m` | 4.00 × 0.25 × 4.00 | 58 |
| `ground/` | `floor_ice_cracking_4m` | 4.00 × 0.25 × 4.00 | 298 |
| `ground/` | `snow_drift_4m` | 4.00 × 0.32 × 4.00 | 90 |
| `ground/` | `stair_fortress_6m` | 6.08 × 2.63 × 6.00 | 276 |
| `walls/` | `wall_fortress_4m` | 4.00 × 3.80 × 0.85 | 250 |
| `walls/` | `wall_fortress_corner` | 1.00 × 3.80 × 1.00 | 114 |
| `walls/` | `wall_fortress_broken_4m` | 4.00 × 3.60 × 0.80 | 182 |
| `walls/` | `wall_arch_4m` | 4.03 × 4.00 × 0.85 | 204 |
| `walls/` | `railing_ice_2m` | 2.00 × 1.20 × 0.45 | 118 |
| `walls/` | `railing_ice_4m` | 4.00 × 1.20 × 0.45 | 214 |
| `structures/` | `bastion_pillar` | 1.50 × 4.95 × 1.50 | 78 |
| `structures/` | `gate_arch_large` | 8.70 × 4.85 × 1.54 | 172 |
| `structures/` | `bridge_deck_4m` | 6.00 × 0.80 × 4.00 | 46 |
| `structures/` | `bridge_pier_8m` | 4.60 × 7.40 × 1.80 | 34 |
| `structures/` | `iceberg_backdrop_a` | 22.00 × 26.00 × 18.00 | 36 |
| `structures/` | `iceberg_backdrop_b` | 32.00 × 18.00 × 22.00 | 36 |
| `mechanics/` | `ice_pillar_intact` | 1.20 × 2.20 × 1.04 | 56 |
| `mechanics/` | `ice_pillar_shattered` | 1.30 × 0.50 × 1.13 | 48 |
| `mechanics/` | `icicle_falling` | 0.69 × 2.20 × 0.66 | 40 |
| `mechanics/` | `warm_brazier` | 1.00 × 1.20 × 1.00 | 88 |
| `mechanics/` | `ice_chute_segment_4m` | 6.00 × 0.50 × 4.00 | 46 |
| `mechanics/` | `ice_crystal_cluster` | 1.60 × 1.80 × 1.39 | 62 |
| `props/` | `lantern_post_3m` | 0.66 × 3.00 × 0.66 | 46 |
| `props/` | `chest_soul_jade` | 1.20 × 0.80 × 0.82 | 66 |
| `props/` | `key_pedestal_ice` | 0.90 × 1.10 × 0.90 | 106 |
| `props/` | `banner_frozen` | 1.00 × 2.60 × 0.20 | 46 |
| `props/` | `ice_shard_debris_s` | 0.54 × 0.35 × 0.46 | 12 |
| `props/` | `snow_mound_s` | 1.19 × 0.35 × 1.09 | 36 |

## 4. Tích hợp & Hạng mục chưa kiểm tra

- **Đã tích hợp vào:** `levels/zone_3_ice/_shared/ice_floor_mat.tres`, `ice_wall_mat.tres`, 6 module trong `levels/zone_3_ice/_shared/modules/`, `objects/ice_puzzle/ice_pillar/`, `objects/ice_hazards/warm_brazier/`.
- **Chưa kiểm tra được trên máy này:**
  - Chưa test build trên **bản export release thật** vì chưa cài export templates `4.7.2.stable` tại `%APPDATA%\Godot\export_templates\4.7.2.stable` hay `D:\GodotData\export_templates\4.7.2.stable`.
  - Các mặt sàn từng phòng và cầu nối trong `levels/zone_3_ice/` hiện vẫn giữ mesh phẳng dùng `ice_floor_mat.tres` / `ice_wall_mat.tres` (đã nâng tông sáng tuyết); các module `ground/` và `walls/` dạng `.glb` sẵn sàng để thay chi tiết từng phòng khi người dùng chốt mở rộng Tier 2 & Tier 3.
  - Chưa nhờ người dùng chơi thử toàn bộ map trong Godot Editor.
