# Vật liệu màu phẳng của Hub

Màu albedo cố ý đậm: nắng Hub (1.5) chiếu gần thẳng lên các mặt phẳng lớn, albedo `#665A44` đã ra pixel kem `#DBD0B2` trên màn hình (đo 12/2026). Màu kem sáng hơn sẽ cháy trắng.

Thay cho vật liệu texture ảnh chụp trong model `assets/models/map_temple/`, để Hub cùng phong cách low-poly màu phẳng với khu Bãi Tập và map Gió. Gắn vào model qua `_subresources` trong file `.gltf.import` (dùng vật liệu ngoài), không sửa file `.gltf`.

| File | Thay cho | Màu | Dùng ở |
|---|---|---|---|
| `stone/floor.tres` | TH_Floor | `#6D5C3C` | Sàn tròn: kem sáng như sàn Bãi Tập |
| `stone/paving.tres` | TH_Paving | `#6D5C3C` | Gạch lát bậc thang, bệ, sân đảo: cùng tông sàn |
| `stone/block.tres` | TH_Block | `#625037` | Đá khối lan can, cầu, khung cổng: kem đậm hơn sàn để tách khối |
| `stone/trim.tres` | TH_Trim | `#403426` | Khắc chìm, đường ron sàn: nâu xám ấm |
| `terrain/rock.tres` | TH_Rock | `#5A4630` | Mặt dưới đảo nổi: đất đá ấm |
| `terrain/farrock.tres` | TH_FarRock | `#4E4A40` | Vách núi xa: xám ấm nhạt, lùi về sau |
| `palace/windwall.tres` | TH_WindWall | `#7A705A` | Tường cung Gió: cẩm thạch ngà |
| `palace/firewall.tres` | TH_FireWall | `#1C1614` | Tường cung Lửa: đá đen ấm |
| `palace/thunderwall.tres` | TH_ThunderWall | `#2A2238` | Tường cung Sét: đá tím |
| `terrain/cloud.tres` | TH_Cloud | `#6E6B66` | Biển mây: trắng ngà |
