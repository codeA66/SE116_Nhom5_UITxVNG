# Bộ model hang băng (map Băng tier 2) — cave_kit v1

Cùng phong cách `../ice_kit`: low-poly, vertex color, không texture, pivot ở đáy giữa, scale / rotation đã apply.
Thư mục chứa nhiều file hơn giới hạn 6 mục con vì là nội bộ kit model (ngoại lệ trong CLAUDE.md).

- Nguồn Blender (ngoài project): `D:/SE116/blend_sources/ice_kit/ice_cave_kit.blend`
  - `build_ice_cave_kit.py`: dựng toàn bộ model
  - `build_ice_cave_preview.py`: ghép thử 1 phòng + render góc camera game
  - `export_cave_kit.py`: xuất từng model ra `.glb`
  - `qa_cave_kit.py`, `qa_cave_render.py`: kiểm tra (tam giác, pháp tuyến, mặt suy biến) + ảnh QA
- Vật liệu: `Ice_VertexColor`, `Ice_VertexColor_Emission`, thay bằng `../ice_import.gd` sau import (đã gán trong `.import`).
- Collider: đặt hình cơ bản trong Godot.

## Mốc

Sàn hang y = 0 (Godot). Lưới 4 m. Mặt trước model (+Z Godot) là phía TRONG phòng.
Camera game nhìn từ +Z: vách phía camera dùng `cave_wall_low_4m` để không che người chơi.

## Danh sách (26 model)

| Nhóm | Model |
|---|---|
| Sàn | `cave_floor_4m`, `cave_floor_16m` (dày 0,4 m, mặt trên phẳng y = 0), `cave_ledge_4m` (bục cao 2 m), `cave_ramp_8m` (dốc lên 2 m trên 8 m theo -Z, rộng 4 m, lan can 0,9 m hai bên) |
| Vách | `cave_wall_4m`, `cave_wall_4m_b` (cao 4,5 m, có nhũ băng), `cave_wall_low_4m` (cao 1,3 m, phía camera), `cave_doorway_4m` (khe cửa 2,8 x 3,4 m; con `Crystal` = 2 đèn tinh thể hai bên) |
| Góc cong (bán kính 4 m, chiếm 1 ô 4 x 4; gốc = điểm góc phòng) | `cave_wall_corner_in` (góc sau, vách cao), `cave_wall_corner_front_l` (góc trước trái, đặt xoay 180°: hạ dần từ vách cao bên hông xuống vách thấp phía trước), `cave_wall_corner_front_r` (góc trước phải, đặt xoay -90°), `cave_rock_column` (cột đá che mối nối lẻ) |
| Trang trí | `ice_stalagmite_l/m`, `ice_pillar` (cột băng 5,4 m), `cave_crystal_lamp` (con `Crystal`, gắn OmniLight3D) |
| Tuyết (mép cao hơn sàn 4 cm để không loang; không cần va chạm) | `snow_drift_wall_4m` (đặt cùng chỗ, cùng góc xoay với vách; nối liền thành dải), `snow_drift_corner` (theo góc cong), `snow_drift_end` (đầu dải 2 m, đặt ở x của đoạn vách + 3; đầu kia lật scale X = -1), `snow_patch_s/m` (mảng tuyết sàn), `snow_rock_pile` (đống đá phủ tuyết cao ~1 m) |
| Câu đố gương | `light_source_pedestal` (tia ra theo +Z ở độ cao 1,2 m; con `Crystal`), `ice_mirror` (đế cố định có 8 vạch nấc 45°; con `Mirror` = tấm gương hai mặt xoay quanh trục đứng, mặt gương qua trục, pháp tuyến ±Z lúc chưa xoay), `light_receiver` (chén nhận ở độ cao 1,2 m; con `Crystal`), `ice_light_door` (lấp khe `cave_doorway_4m`; con `Slab` = tấm băng tan khi mở, con `Seal` = dấu ấn) |
