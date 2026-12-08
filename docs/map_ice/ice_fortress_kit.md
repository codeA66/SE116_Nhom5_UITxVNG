# Ice Map Fortress Kit (`assets/models/map_ice/fortress_kit/`)

Tài liệu quy cách kỹ thuật cho bộ kit/model Map Băng (**Gói 4: Pháo Đài + Hồ Băng**). Đọc kèm `docs/art_style_guide.md` và `docs/map_building_rules.md`.

## 1. Tham khảo nghệ thuật & Bố cục

- **Death's Door** (*Castle Lockstone*, *Old Watchtowers*): pháo đài đá cổ phủ tuyết góc nhìn top-down 3/4, dùng lò lửa ấm cắt ngang tông lạnh để dẫn hướng thị giác.
- **Tunic** (*The Mountain Door*): nhân vật cáo cam trong thế giới low-poly sắc cạnh; mặt sàn sạch ít nhiễu, tường tối hơn sàn để nổi bật nhân vật và vệt chém trắng ngà từ camera 38 m.
- **Hyper Light Drifter** (*North Mountain*): tàn tích khối hình học kết hợp tinh thể băng nhọn, tương phản giữa bóng xanh chàm và điểm sáng cyan.

## 2. Quy cách kỹ thuật

- **Đơn vị & trục:** `1 unit = 1 m`, Y hướng lên, mặt trước **+Z** trong Godot (`-Y` trong Blender).
- **Pivot:**
  - Sàn & mặt cầu/máng trượt (`walkable_y0 = true`): mặt trên đi được nằm đúng **`y = 0`**, phần dày đi xuống `y < 0`, xóa mặt đáy khuất.
  - Tường, trụ, cơ chế, prop (`walkable_y0 = false`): pivot ở **đáy giữa** (`y = 0`).
- **Lưới:** bám lưới 2 m (`2×2`, `4×4`, tường `4 m`, cầu `6×4 m`).
- **Màu sắc:** Vertex Color (`COLOR_0`, linear), **không texture**.
- **Material:** dùng chung `ice_vertex_color.tres`, tối đa 2 material/model; các slot đặc biệt:
  - `Ice_Glow_Cold`: phát sáng lạnh `#5CF0FF` (energy `1.1`) — đèn băng, pha lê, cổng, bệ khóa.
  - `Ice_Glow_Warm`: phát sáng ấm `#FFA040` (energy `1.5`) — **chỉ** dùng cho than/lửa của `WarmBrazier`.
  - `Ice_Glossy`: giữ vertex color, `roughness = 0.25` — dùng cho mặt băng trơn / tinh thể băng.
- **Tệp nguồn `.blend`:** lưu ngoài project tại `C:\Users\thinh\Desktop\DoAn\VNG\DoAnVNG\IceMap\`.

## 3. Bảng màu (Tông Sáng Tuyết)

| Thành phần | Màu Hex (sRGB tham chiếu) | Ghi chú |
|---|---|---|
| Sàn đá phủ tuyết (walkable) | `#76879B` / `#687A8F` + viền tuyết `#B8D0E4` | Sáng tuyết, giữ tương phản cho Foxy cam & vệt chém trắng ngà |
| Tường pháo đài, trụ, lan can | Thân `#3D4C5F` / chân `#2F3C4D`, tuyết đỉnh `#C2D7EA` | Thân tường tối hơn sàn ≥ 0.05 luminance |
| Băng trơn (`IceSurface`) | `#7EC8E3`, vát sáng `#B8ECFA` | Dùng `Ice_Glossy` (`roughness = 0.25`) |
| Băng nứt (`CrackingIce`) | `#69B0D0`, rãnh nứt `#243B55` | Rãnh nứt hình học đọc rõ từ 38 m |
| Tuyết sâu (`DeepSnow`) | `#C6DCED`, bóng `#8EAAC4` | Không dùng `#FFFFFF` gắt |
| Núi băng nền xa | `#3A5B7A` → `#688FAD` | Phân tầng sáng-tối |
| Phát sáng lạnh (`Ice_Glow_Cold`) | `#5CF0FF` | Cổng, đèn, pha lê, bệ khóa |
| Phát sáng ấm (`Ice_Glow_Warm`) | `#FFA040` | Chỉ dùng cho `warm_brazier` |

## 4. Danh sách 30 Model (5 nhóm × 6 model)

- `ground/`: `floor_stone_2m`, `floor_stone_4m`, `floor_ice_slippery_4m`, `floor_ice_cracking_4m`, `snow_drift_4m`, `stair_fortress_6m`
- `walls/`: `wall_fortress_4m`, `wall_fortress_corner`, `wall_fortress_broken_4m`, `wall_arch_4m`, `railing_ice_2m`, `railing_ice_4m`
- `structures/`: `bastion_pillar`, `gate_arch_large`, `bridge_deck_4m`, `bridge_pier_8m`, `iceberg_backdrop_a`, `iceberg_backdrop_b`
- `mechanics/`: `ice_pillar_intact`, `ice_pillar_shattered`, `icicle_falling`, `warm_brazier`, `ice_chute_segment_4m`, `ice_crystal_cluster`
- `props/`: `lantern_post_3m`, `chest_soul_jade`, `key_pedestal_ice`, `banner_frozen`, `ice_shard_debris_s`, `snow_mound_s`

## 5. Use Case & Test Case (TDD — `tests/kits/map_ice/test_ice_kit.tscn`)

| Use Case | Test Case | Điều kiện đạt (PASS) |
|---|---|---|
| UC-1: Toàn vẹn danh mục asset | TC-1.1 | `manifest.json` hợp lệ, đủ 30 `.glb` tồn tại và nạp được `PackedScene` |
| UC-2: Hiệu năng & quy cách kỹ thuật | TC-2.1 | Tổng số tam giác `<= max_tris`; mọi `MeshInstance3D` có `ARRAY_COLOR` |
| UC-2: Sạch scene import | TC-2.2 | Không nhúng `Camera3D`/`Light3D`; tối đa 2 material mỗi mesh; đúng material chuẩn |
| UC-3: Kích thước & pivot | TC-3.1 | AABB khớp `expected_size` trong sai số `0.20 m`; sàn có `end.y ≈ 0`; vật đứng có `position.y >= -0.05` |
| UC-4: Chống z-fighting nội bộ | TC-4.1 | Không có cặp `MeshInstance3D` con trong cùng `.glb` có mặt song song trùng nhau `< 0.02 m` |
| UC-5: Tách mesh tương tác | TC-5.1 | Các node trong `separate_meshes` (như `ChestLid`, `FlameCore`) tồn tại đúng tên |
